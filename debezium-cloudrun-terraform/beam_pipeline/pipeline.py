#!/usr/bin/env python3
"""
Apache Beam streaming pipeline for Debezium CDC events from Pub/Sub.

Flow:
  Pub/Sub subscription -> parse Debezium JSON -> transform -> BigQuery
                                      \-> invalid records -> Pub/Sub dead-letter topic

This is a starter pipeline. Adjust the output schema and transformation rules
for the target system used in your project.
"""

from __future__ import annotations

import json
import logging
import time
from datetime import datetime, timezone
from typing import Any, Dict, Iterable, Tuple

import apache_beam as beam
from apache_beam.io import ReadFromPubSub, WriteToBigQuery, WriteToPubSub
from apache_beam.options.pipeline_options import PipelineOptions, SetupOptions, StandardOptions
from apache_beam.pvalue import TaggedOutput


class CdcPipelineOptions(PipelineOptions):
    """Custom command-line options for the CDC pipeline."""

    @classmethod
    def _add_argparse_args(cls, parser):
        parser.add_argument(
            "--input_subscription",
            required=True,
            help="Input Pub/Sub subscription, for example projects/<project>/subscriptions/sqlserver-cdc-events-sub",
        )
        parser.add_argument(
            "--output_table",
            required=True,
            help="BigQuery output table, for example <project>:cdc_dataset.cdc_events",
        )
        parser.add_argument(
            "--deadletter_topic",
            required=True,
            help="Pub/Sub topic for invalid records, for example projects/<project>/topics/sqlserver-cdc-deadletter",
        )


def _json_dumps(value: Any) -> str | None:
    """Safely serialise a value as compact JSON."""
    if value is None:
        return None
    return json.dumps(value, separators=(",", ":"), ensure_ascii=False)


def _normalise_debezium_message(message: Dict[str, Any]) -> Dict[str, Any]:
    """
    Normalise common Debezium event shapes.

    Debezium JSON often appears as either:
      {"schema": {...}, "payload": {...}}
    or directly as:
      {"before": {...}, "after": {...}, "op": "c", "source": {...}}
    """
    payload = message.get("payload", message)
    if not isinstance(payload, dict):
        raise ValueError("Debezium payload is not a JSON object")
    return payload


def _extract_table_identity(source: Dict[str, Any]) -> Tuple[str | None, str | None, str | None]:
    """Extract database/schema/table from Debezium source metadata."""
    database = source.get("db") or source.get("database")
    schema = source.get("schema")
    table = source.get("table")
    return database, schema, table


class ParseDebeziumEventFn(beam.DoFn):
    """Parse and flatten a Debezium CDC event into a BigQuery-friendly row."""

    VALID_TAG = "valid"
    INVALID_TAG = "invalid"

    def process(self, element: bytes, *args, **kwargs) -> Iterable[Dict[str, Any]]:
        raw_message = element.decode("utf-8") if isinstance(element, bytes) else str(element)
        processed_at = datetime.now(timezone.utc).isoformat()

        try:
            message = json.loads(raw_message)
            payload = _normalise_debezium_message(message)

            operation = payload.get("op")
            source = payload.get("source") or {}
            if not isinstance(source, dict):
                source = {}

            before = payload.get("before")
            after = payload.get("after")
            database, schema, table = _extract_table_identity(source)

            # Prefer after image for inserts/updates/snapshot reads, before image for deletes.
            current_record = after if operation in ("c", "u", "r") else before

            row = {
                "event_id": self._build_event_id(source, payload, raw_message),
                "operation": operation,
                "database_name": database,
                "schema_name": schema,
                "table_name": table,
                "event_ts_ms": payload.get("ts_ms"),
                "source_ts_ms": source.get("ts_ms"),
                "before_json": _json_dumps(before),
                "after_json": _json_dumps(after),
                "record_json": _json_dumps(current_record),
                "source_json": _json_dumps(source),
                "raw_message": raw_message,
                "processed_at": processed_at,
            }

            if operation not in ("c", "u", "d", "r"):
                raise ValueError(f"Unexpected Debezium operation type: {operation}")

            yield TaggedOutput(self.VALID_TAG, row)

        except Exception as exc:  # Keep the streaming job alive and route bad records.
            logging.exception("Failed to parse Debezium event")
            error_row = {
                "error_message": str(exc),
                "raw_message": raw_message,
                "processed_at": processed_at,
            }
            yield TaggedOutput(self.INVALID_TAG, error_row)

    @staticmethod
    def _build_event_id(source: Dict[str, Any], payload: Dict[str, Any], raw_message: str) -> str:
        """
        Build a stable-ish event identifier from Debezium metadata.

        For production, prefer a source-specific unique identifier such as LSN + table + key
        where available. This fallback keeps the starter pipeline generic.
        """
        parts = [
            str(source.get("server") or source.get("db") or "unknown"),
            str(source.get("schema") or "unknown"),
            str(source.get("table") or "unknown"),
            str(source.get("commit_lsn") or source.get("change_lsn") or source.get("lsn") or "unknown_lsn"),
            str(payload.get("op") or "unknown_op"),
            str(payload.get("ts_ms") or int(time.time() * 1000)),
        ]
        return "|".join(parts)


class EncodeDeadLetterFn(beam.DoFn):
    """Encode invalid records as JSON bytes for Pub/Sub."""

    def process(self, element: Dict[str, Any]) -> Iterable[bytes]:
        yield json.dumps(element, ensure_ascii=False).encode("utf-8")


BIGQUERY_SCHEMA = {
    "fields": [
        {"name": "event_id", "type": "STRING", "mode": "NULLABLE"},
        {"name": "operation", "type": "STRING", "mode": "NULLABLE"},
        {"name": "database_name", "type": "STRING", "mode": "NULLABLE"},
        {"name": "schema_name", "type": "STRING", "mode": "NULLABLE"},
        {"name": "table_name", "type": "STRING", "mode": "NULLABLE"},
        {"name": "event_ts_ms", "type": "INTEGER", "mode": "NULLABLE"},
        {"name": "source_ts_ms", "type": "INTEGER", "mode": "NULLABLE"},
        {"name": "before_json", "type": "STRING", "mode": "NULLABLE"},
        {"name": "after_json", "type": "STRING", "mode": "NULLABLE"},
        {"name": "record_json", "type": "STRING", "mode": "NULLABLE"},
        {"name": "source_json", "type": "STRING", "mode": "NULLABLE"},
        {"name": "raw_message", "type": "STRING", "mode": "NULLABLE"},
        {"name": "processed_at", "type": "TIMESTAMP", "mode": "NULLABLE"},
    ]
}


def run(argv=None) -> None:
    pipeline_options = PipelineOptions(argv)
    pipeline_options.view_as(SetupOptions).save_main_session = True
    pipeline_options.view_as(StandardOptions).streaming = True

    cdc_options = pipeline_options.view_as(CdcPipelineOptions)

    with beam.Pipeline(options=pipeline_options) as pipeline:
        parsed = (
            pipeline
            | "Read CDC events from Pub/Sub" >> ReadFromPubSub(subscription=cdc_options.input_subscription)
            | "Parse Debezium events" >> beam.ParDo(ParseDebeziumEventFn()).with_outputs(
                ParseDebeziumEventFn.VALID_TAG,
                ParseDebeziumEventFn.INVALID_TAG,
            )
        )

        valid_events = parsed[ParseDebeziumEventFn.VALID_TAG]
        invalid_events = parsed[ParseDebeziumEventFn.INVALID_TAG]

        valid_events | "Write valid CDC rows to BigQuery" >> WriteToBigQuery(
            table=cdc_options.output_table,
            schema=BIGQUERY_SCHEMA,
            write_disposition=beam.io.BigQueryDisposition.WRITE_APPEND,
            create_disposition=beam.io.BigQueryDisposition.CREATE_IF_NEEDED,
        )

        (
            invalid_events
            | "Encode dead-letter records" >> beam.ParDo(EncodeDeadLetterFn())
            | "Write invalid records to Pub/Sub dead-letter topic" >> WriteToPubSub(topic=cdc_options.deadletter_topic)
        )


if __name__ == "__main__":
    logging.getLogger().setLevel(logging.INFO)
    run()
