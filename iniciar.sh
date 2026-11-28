#!/bin/bash
# =============================================
# iniciar.sh - Levanta TODO el sistema Pedidos360
# Uso: bash ~/Pedidos_360-main/iniciar.sh
# =============================================

cd ~/Pedidos_360-main
mkdir -p logs

echo "================================================"
echo "   PEDIDOS360 - INICIANDO SISTEMA COMPLETO"
echo "================================================"

# --- 0. LIMPIAR LOGS (evita disco lleno) ---
echo ""
echo "[0/8] Limpiando logs antiguos..."
> logs/bff.log
> logs/ordenes.log
> logs/catalogo.log
> logs/mensajeria.log
> logs/kafka-admin.log
> logs/streaming.log
> logs/frontend.log
echo "    Logs limpiados. Disco: $(df -h / | tail -1 | awk '{print $4}') disponibles"

# --- 1. SWAP ---
echo ""
echo "[1/8] Configurando SWAP..."
if swapon --show | grep -q swapfile 2>/dev/null; then
    echo "    SWAP ya activa"
else
    sudo swapoff /swapfile 2>/dev/null || true
    sudo fallocate -l 8G /swapfile 2>/dev/null || true
    sudo chmod 600 /swapfile 2>/dev/null || true
    sudo mkswap /swapfile 2>/dev/null || true
    sudo swapon /swapfile 2>/dev/null || true
    echo "    SWAP activada (8GB)"
fi
free -h | grep Swap

# --- 2. DETENER SERVICIOS PREVIOS ---
echo ""
echo "[2/8] Deteniendo servicios previos..."
pkill -f "pedidos360" 2>/dev/null || true
pkill -f "ng serve" 2>/dev/null || true
sleep 2
echo "    Servicios anteriores detenidos"

# --- 3. DOCKER INFRAESTRUCTURA ---
echo ""
echo "[3/8] Levantando Docker (Zookeeper x3, Kafka x3, RabbitMQ x2, MySQL...)..."
# Limpiar contenedores y volúmenes de Kafka para evitar conflictos
docker compose rm -f kafka-broker-1 kafka-broker-2 kafka-broker-3 2>/dev/null || true
docker volume rm pedidos360_kafka1_data pedidos360_kafka2_data pedidos360_kafka3_data 2>/dev/null || true
docker rm -f kafka-ui-pedidos360 2>/dev/null || true

# Levantar Zookeeper ensemble (3 nodos)
echo "    Levantando Zookeeper ensemble (3 nodos)..."
docker compose up -d --no-deps --remove-orphans zookeeper-1 zookeeper-2 zookeeper-3

# Esperar que el ensemble esté listo
echo "    Esperando Zookeeper ensemble (20s)..."
sleep 20

# Levantar RabbitMQ nodo 1
echo "    Levantando RabbitMQ nodo 1..."
docker compose up -d --no-deps --remove-orphans rabbitmq-1
echo "    Esperando RabbitMQ-1 (25s)..."
sleep 25

# Levantar RabbitMQ nodo 2 (depende de rabbitmq-1)
echo "    Levantando RabbitMQ nodo 2..."
docker compose up -d --no-deps --remove-orphans rabbitmq-2
echo "    Esperando RabbitMQ-2 (15s)..."
sleep 15

# Levantar resto de infraestructura
docker compose up -d --no-deps --remove-orphans mysql prometheus grafana

# Levantar brokers Kafka
echo "    Levantando Kafka brokers (3 nodos)..."
docker compose up -d --no-deps --remove-orphans kafka-broker-1 kafka-broker-2 kafka-broker-3
echo "    Docker OK"

# --- 4. FORMAR CLUSTER RABBITMQ ---
echo ""
echo "[4/8] Formando cluster RabbitMQ (nodo 2 se une a nodo 1)..."
docker exec rabbitmq-2 rabbitmqctl stop_app 2>/dev/null || true
sleep 3
docker exec rabbitmq-2 rabbitmqctl reset 2>/dev/null || true
sleep 2
docker exec rabbitmq-2 rabbitmqctl join_cluster rabbit@rabbitmq-1 2>/dev/null && echo "    join_cluster OK" || echo "    WARN: join_cluster falló, puede que ya estén en cluster"
docker exec rabbitmq-2 rabbitmqctl start_app 2>/dev/null || true
sleep 3
echo "    Estado cluster RabbitMQ:"
docker exec rabbitmq-1 rabbitmqctl cluster_status 2>/dev/null | grep -E "Nodes|Running" || echo "    (verificar manualmente)"

# --- 5. KAFKA UI ---
echo ""
echo "[5/8] Levantando Kafka UI (puerto 8090)..."
# Siempre borramos y recreamos para evitar conflictos de nombre
docker rm -f kafka-ui-pedidos360 2>/dev/null || true
docker run -d \
    --name kafka-ui-pedidos360 \
    --network pedidos360-network \
    -p 8090:8080 \
    -e KAFKA_CLUSTERS_0_NAME=pedidos360-cluster \
    -e KAFKA_CLUSTERS_0_BOOTSTRAPSERVERS="kafka-broker-1:9092,kafka-broker-2:9093,kafka-broker-3:9094" \
    -e KAFKA_CLUSTERS_0_ZOOKEEPER="zookeeper-1:2181,zookeeper-2:2181,zookeeper-3:2181" \
    -e DYNAMIC_CONFIG_ENABLED=true \
    provectuslabs/kafka-ui:latest
echo "    Kafka UI OK"

# --- 6. TOPICOS KAFKA ---
echo ""
echo "[6/8] Esperando Kafka (30s) y creando topicos..."
sleep 30
docker exec kafka-broker-1 kafka-topics \
    --create --if-not-exists \
    --bootstrap-server kafka-broker-1:9092 \
    --topic pedidos.stream \
    --partitions 3 \
    --replication-factor 3 2>/dev/null && echo "    Topico pedidos.stream OK" || echo "    WARN: pedidos.stream fallido"
docker exec kafka-broker-1 kafka-topics \
    --create --if-not-exists \
    --bootstrap-server kafka-broker-1:9092 \
    --topic productos.analytics \
    --partitions 3 \
    --replication-factor 3 2>/dev/null && echo "    Topico productos.analytics OK" || echo "    WARN: productos.analytics fallido"

# --- 7. MICROSERVICIOS JAVA ---
echo ""
echo "[7/8] Arrancando microservicios Java (logging WARN, heap 256m)..."
JAVA_OPTS="-Xmx256m -Dlogging.level.root=WARN -Dlogging.level.com.example=INFO"

nohup java $JAVA_OPTS -jar $(ls pedidos360-bff/build/libs/*.jar | grep -v plain) > logs/bff.log 2>&1 &
echo "    BFF (8080) PID $!"
sleep 3

nohup java $JAVA_OPTS -jar $(ls pedidos360-ordenes/build/libs/*.jar | grep -v plain) > logs/ordenes.log 2>&1 &
echo "    Ordenes (8081) PID $!"
sleep 3

nohup java $JAVA_OPTS -jar $(ls pedidos360-catalogo/build/libs/*.jar | grep -v plain) > logs/catalogo.log 2>&1 &
echo "    Catalogo (8082) PID $!"
sleep 3

nohup java $JAVA_OPTS -jar $(ls pedidos360-mensajeria/build/libs/*.jar | grep -v plain) > logs/mensajeria.log 2>&1 &
echo "    Mensajeria (8083) PID $!"
sleep 3

nohup java $JAVA_OPTS -jar $(ls pedidos360-kafka-admin/build/libs/*.jar | grep -v plain) > logs/kafka-admin.log 2>&1 &
echo "    Kafka Admin (8084) PID $!"
sleep 3

nohup java $JAVA_OPTS -jar $(ls pedidos360-streaming/build/libs/*.jar | grep -v plain) > logs/streaming.log 2>&1 &
echo "    Kafka Streaming (8085) PID $!"

# --- 8. FRONTEND ANGULAR ---
echo ""
echo "[8/8] Arrancando Frontend Angular (puerto 4200)..."
cd pedidos360-frontend
nohup npx ng serve --host 0.0.0.0 --port 4200 > ../logs/frontend.log 2>&1 &
echo "    Frontend (4200) PID $!"
cd ..

# --- RESULTADO ---
echo ""
echo "================================================"
echo "   Esperando que los servicios arranquen (90s)..."
echo "================================================"
sleep 90

IP=$(curl -s http://169.254.169.254/latest/meta-data/public-ipv4 2>/dev/null || echo "100.56.50.91")
echo ""
echo "--- VERIFICACION FINAL ---"
echo "Procesos Java activos : $(ps aux | grep java | grep -v grep | wc -l)"
echo "Contenedores Docker   : $(docker ps --format '{{.Names}}' | wc -l)"
echo "Disco disponible      : $(df -h / | tail -1 | awk '{print $4}')"
echo "Memoria disponible    : $(free -h | grep Mem | awk '{print $7}')"
echo "Swap en uso           : $(free -h | grep Swap | awk '{print $3}')"
echo ""
echo "--- VERIFICAR CLUSTERS ---"
echo "Zookeeper-1 status:"
docker exec zookeeper-1 zkServer.sh status 2>/dev/null | grep Mode || echo "  (esperando...)"
echo "Zookeeper-2 status:"
docker exec zookeeper-2 zkServer.sh status 2>/dev/null | grep Mode || echo "  (esperando...)"
echo "Zookeeper-3 status:"
docker exec zookeeper-3 zkServer.sh status 2>/dev/null | grep Mode || echo "  (esperando...)"
echo "RabbitMQ cluster:"
docker exec rabbitmq-1 rabbitmqctl cluster_status 2>/dev/null | grep -A2 "Running" || echo "  (esperando...)"
echo ""
echo "--- URLs ---"
echo "  Frontend     : http://$IP:4200"
echo "  Kafka UI     : http://$IP:8090"
echo "  RabbitMQ UI  : http://$IP:15672"
echo "  BFF          : http://$IP:8080"
echo "  Kafka Admin  : http://$IP:8084"
echo "  Kafka Stream : http://$IP:8085"
echo ""
echo "================================================"
echo "   LISTO!"
echo "================================================"
