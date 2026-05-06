# Dataflow Flex Template container for the Apache Beam Python CDC pipeline.
# Build this image with Cloud Build and then create a Flex Template spec in Cloud Storage.

FROM gcr.io/dataflow-templates-base/python3-template-launcher-base:latest

ARG WORKDIR=/template
WORKDIR ${WORKDIR}

COPY requirements.txt .
RUN pip install --no-cache-dir -r requirements.txt

COPY pipeline.py .

# Dataflow template launcher settings.
ENV FLEX_TEMPLATE_PYTHON_PY_FILE="${WORKDIR}/pipeline.py"
ENV FLEX_TEMPLATE_PYTHON_REQUIREMENTS_FILE="${WORKDIR}/requirements.txt"
