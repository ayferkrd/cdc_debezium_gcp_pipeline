FROM quay.io/debezium/server:3.0

# Add SQL Server JDBC driver if it is not already included in your image.
# Download the correct driver version from Microsoft and copy it into the image.
COPY mssql-jdbc.jar /debezium/lib/

# Copy Debezium Server configuration.
COPY application.properties /debezium/conf/application.properties

# Cloud Run expects the container to listen on the PORT environment variable.
# Debezium Server / Quarkus can expose HTTP health endpoints on this port.
ENV QUARKUS_HTTP_HOST=0.0.0.0
ENV QUARKUS_HTTP_PORT=${PORT}

EXPOSE 8080