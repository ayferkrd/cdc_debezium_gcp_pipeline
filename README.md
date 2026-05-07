# Lightweight CDC Pipeline on Google Cloud with Debezium

This repository contains the supporting code for the article:
https://medium.com/@ayfer.kucukerdonmez/lightweight-cdc-pipeline-on-google-cloud-with-debezium-e40422d50dfa

**Lightweight CDC Pipeline on Google Cloud with Debezium**

Article link: `<add article link here>`

The article explains how to build a lightweight real-time CDC pipeline on Google Cloud using:

- Microsoft SQL Server as the source database
- Debezium Server for change data capture
- Google Cloud Pub/Sub as the event layer
- Apache Beam with Cloud Dataflow for stream processing
- Terraform for Google Cloud infrastructure provisioning

The main idea is to use **Debezium Server without Kafka/Kafka Connect** and publish CDC events directly to **Pub/Sub**, where they can be consumed by a real-time **Dataflow** pipeline.

---

## Architecture

```text
SQL Server
   ↓
Debezium Server on Cloud Run
   ↓
Google Cloud Pub/Sub
   ↓
Apache Beam pipeline on Cloud Dataflow
   ↓
Downstream target
