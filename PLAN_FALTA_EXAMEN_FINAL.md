# 🎯 PLAN: LO QUE FALTA PARA 100% EN EXAMEN FINAL (EFT)

**Fecha actualización:** 28 Noviembre 2026  
**Sistema:** Pedidos360 - AWS EC2 (100.56.50.91)  
**Objetivo:** Pasar de 77/100 → 100/100 en EFT (40% del curso)

---

## ✅ ESTADO ACTUAL DEL SISTEMA (Verificado 28/11/2026)

El sistema está **casi completo**. Se revisó el `docker-compose.yml` actual y se confirma:

| Componente | Estado Actual | Requerido por EFT |
|------------|--------------|-------------------|
| **RabbitMQ** | ❌ 1 nodo (`rabbitmq-pedidos360`) | 2 nodos en cluster |
| **Zookeeper** | ❌ 1 nodo (`zookeeper-pedidos360`) | 3 nodos en ensemble |
| **Kafka Brokers** | ✅ 3 brokers | ✅ 3 brokers |
| **Kafka UI** | ✅ Funcional | ✅ Funcional |
| **MySQL** | ✅ Funcional | ✅ Funcional |
| **Microservicios Java** | ✅ 6 servicios | ✅ Funcional |
| **Frontend Angular** | ✅ Funcional | ✅ Funcional |
| **Azure AD / OAuth2** | ✅ Funcional | ✅ Funcional |
| **Kafka Streaming** | ✅ 2 tópicos, 3 particiones, 3 réplicas | ✅ Funcional |

---

## ❌ LO QUE FALTA (2 cosas críticas)

| Componente | Tienes Ahora | Examen Requiere | Puntos en Juego |
|------------|--------------|-----------------|-----------------| 
| **Zookeeper** | 1 nodo | **3 nodos en ensemble** | 15% del EFT |
| **RabbitMQ** | 1 nodo | **2 nodos en cluster** | 8% del EFT |

**Sin arreglar esto:** Nota EFT ≈ **5.7/7.0**  
**Arreglando esto:** Nota EFT = **7.0/7.0** ✅

---

## 📊 NOTA ACTUAL vs OBJETIVO

### Desglose del Examen Final (EFT - 40% del curso):

| Indicador | Ponderación | Estado Actual | Puntos |
|-----------|-------------|---------------|--------|
| Backend funcional | 11% | ✅ Completo | 11/11 |
| Frontend funcional | 9% | ✅ Completo | 9/9 |
| Frontend con OAuth2 IDaaS | 6% | ✅ Completo | 6/6 |
| Backend valida JWT | 6% | ✅ Completo | 6/6 |
| BD Cloud integrada | 6% | ✅ Completo | 6/6 |
| **Docker-compose RabbitMQ cluster** | **8%** | **❌ FALTA** | **0/8** |
| Microservicios con RabbitMQ | 12% | ✅ Completo | 12/12 |
| DLQ integradas | 6% | ✅ Completo | 6/6 |
| Microservicio admin RabbitMQ | 6% | ✅ Completo | 6/6 |
| **Docker-compose Kafka (3 Zookeeper + 3 brokers)** | **15%** | **❌ FALTA** | **0/15** |
| Microservicios con Kafka | 10% | ✅ Completo | 10/10 |
| Microservicio admin Kafka | 5% | ✅ Completo | 5/5 |
| **TOTAL** | **100%** | | **77/100** |

---

## 🛠️ PLAN DE ACCIÓN: QUÉ HAY QUE HACER

### TAREA 1: Cambiar `docker-compose.yml` → 3 Zookeeper + 2 RabbitMQ

#### Cambio A: Reemplazar el único `zookeeper:` por 3 nodos

**Eliminar (líneas 76-95 del docker-compose.yml actual):**
```yaml
zookeeper:
  image: confluentinc/cp-zookeeper:7.5.0
  container_name: zookeeper-pedidos360
  ports:
    - "2181:2181"
  environment:
    ZOOKEEPER_CLIENT_PORT: 2181
    ZOOKEEPER_TICK_TIME: 2000
    KAFKA_HEAP_OPTS: "-Xmx256M -Xms128M"
  mem_limit: 350m
  ...
```

**Agregar (3 nodos ensemble):**
```yaml
zookeeper-1:
  image: confluentinc/cp-zookeeper:7.5.0
  container_name: zookeeper-1
  ports:
    - "2181:2181"
  environment:
    ZOOKEEPER_SERVER_ID: 1
    ZOOKEEPER_CLIENT_PORT: 2181
    ZOOKEEPER_TICK_TIME: 2000
    ZOOKEEPER_SERVERS: zookeeper-1:2888:3888;zookeeper-2:2888:3888;zookeeper-3:2888:3888
    KAFKA_HEAP_OPTS: "-Xmx256M -Xms128M"
  mem_limit: 350m
  volumes:
    - zookeeper1_data:/var/lib/zookeeper/data
    - zookeeper1_logs:/var/lib/zookeeper/log
  networks:
    - pedidos360-network
  healthcheck:
    test: ["CMD-SHELL", "echo stat | nc localhost 2181"]
    interval: 10s
    timeout: 5s
    retries: 5

zookeeper-2:
  image: confluentinc/cp-zookeeper:7.5.0
  container_name: zookeeper-2
  ports:
    - "2182:2181"
  environment:
    ZOOKEEPER_SERVER_ID: 2
    ZOOKEEPER_CLIENT_PORT: 2181
    ZOOKEEPER_TICK_TIME: 2000
    ZOOKEEPER_SERVERS: zookeeper-1:2888:3888;zookeeper-2:2888:3888;zookeeper-3:2888:3888
    KAFKA_HEAP_OPTS: "-Xmx256M -Xms128M"
  mem_limit: 350m
  volumes:
    - zookeeper2_data:/var/lib/zookeeper/data
    - zookeeper2_logs:/var/lib/zookeeper/log
  networks:
    - pedidos360-network
  healthcheck:
    test: ["CMD-SHELL", "echo stat | nc localhost 2181"]
    interval: 10s
    timeout: 5s
    retries: 5

zookeeper-3:
  image: confluentinc/cp-zookeeper:7.5.0
  container_name: zookeeper-3
  ports:
    - "2183:2181"
  environment:
    ZOOKEEPER_SERVER_ID: 3
    ZOOKEEPER_CLIENT_PORT: 2181
    ZOOKEEPER_TICK_TIME: 2000
    ZOOKEEPER_SERVERS: zookeeper-1:2888:3888;zookeeper-2:2888:3888;zookeeper-3:2888:3888
    KAFKA_HEAP_OPTS: "-Xmx256M -Xms128M"
  mem_limit: 350m
  volumes:
    - zookeeper3_data:/var/lib/zookeeper/data
    - zookeeper3_logs:/var/lib/zookeeper/log
  networks:
    - pedidos360-network
  healthcheck:
    test: ["CMD-SHELL", "echo stat | nc localhost 2181"]
    interval: 10s
    timeout: 5s
    retries: 5
```

**Actualizar los 3 brokers Kafka** (cambiar `KAFKA_ZOOKEEPER_CONNECT`):
```yaml
# En kafka-broker-1, kafka-broker-2 y kafka-broker-3:
KAFKA_ZOOKEEPER_CONNECT: zookeeper-1:2181,zookeeper-2:2181,zookeeper-3:2181

# Y en depends_on de cada broker:
depends_on:
  zookeeper-1:
    condition: service_healthy
  zookeeper-2:
    condition: service_healthy
  zookeeper-3:
    condition: service_healthy
```

**Actualizar kafka-ui** (cambiar referencia de zookeeper):
```yaml
# En kafka-ui environment:
KAFKA_CLUSTERS_0_ZOOKEEPER: zookeeper-1:2181,zookeeper-2:2181,zookeeper-3:2181
```

---

#### Cambio B: Reemplazar el único `rabbitmq:` por 2 nodos en cluster

**Eliminar (líneas 2-16 del docker-compose.yml actual):**
```yaml
rabbitmq:
  image: rabbitmq:3.13-management
  container_name: rabbitmq-pedidos360
  hostname: rabbitmq-host
  ports:
    - "5672:5672"
    - "15672:15672"
    - "15692:15692"
  ...
```

**Agregar (2 nodos cluster):**
```yaml
rabbitmq-1:
  image: rabbitmq:3.13-management
  container_name: rabbitmq-1
  hostname: rabbitmq-1
  ports:
    - "5672:5672"
    - "15672:15672"
  environment:
    RABBITMQ_ERLANG_COOKIE: 'SWQOKODSQALRPCLNMEQG'
    RABBITMQ_DEFAULT_USER: ${RABBITMQ_USER:-guest}
    RABBITMQ_DEFAULT_PASS: ${RABBITMQ_PASS:-guest}
    RABBITMQ_DEFAULT_VHOST: /
  volumes:
    - rabbitmq1_data:/var/lib/rabbitmq
  networks:
    - pedidos360-network

rabbitmq-2:
  image: rabbitmq:3.13-management
  container_name: rabbitmq-2
  hostname: rabbitmq-2
  ports:
    - "5673:5672"
    - "15673:15672"
  environment:
    RABBITMQ_ERLANG_COOKIE: 'SWQOKODSQALRPCLNMEQG'
    RABBITMQ_DEFAULT_USER: ${RABBITMQ_USER:-guest}
    RABBITMQ_DEFAULT_PASS: ${RABBITMQ_PASS:-guest}
    RABBITMQ_DEFAULT_VHOST: /
  volumes:
    - rabbitmq2_data:/var/lib/rabbitmq
  networks:
    - pedidos360-network
  depends_on:
    - rabbitmq-1
```

**Actualizar volumes** (agregar los nuevos):
```yaml
volumes:
  # ... los existentes ...
  zookeeper1_data:
    name: pedidos360_zookeeper1_data
  zookeeper1_logs:
    name: pedidos360_zookeeper1_logs
  zookeeper2_data:
    name: pedidos360_zookeeper2_data
  zookeeper2_logs:
    name: pedidos360_zookeeper2_logs
  zookeeper3_data:
    name: pedidos360_zookeeper3_data
  zookeeper3_logs:
    name: pedidos360_zookeeper3_logs
  rabbitmq1_data:
    name: pedidos360_rabbitmq1_data
  rabbitmq2_data:
    name: pedidos360_rabbitmq2_data
```

---

### TAREA 2: Actualizar `iniciar.sh`

Agregar después de `docker compose up -d`:
```bash
# Esperar RabbitMQ-1 listo
echo "Esperando RabbitMQ-1..."
sleep 20

# Unir rabbitmq-2 al cluster
echo "Formando cluster RabbitMQ..."
docker exec rabbitmq-2 rabbitmqctl stop_app
docker exec rabbitmq-2 rabbitmqctl reset
docker exec rabbitmq-2 rabbitmqctl join_cluster rabbit@rabbitmq-1
docker exec rabbitmq-2 rabbitmqctl start_app
echo "✅ Cluster RabbitMQ formado"
docker exec rabbitmq-1 rabbitmqctl cluster_status
```

---

### TAREA 3: Verificar en AWS después de implementar

```bash
# 1. Verificar 3 Zookeeper
docker ps | grep zookeeper
docker exec zookeeper-1 zkServer.sh status
docker exec zookeeper-2 zkServer.sh status
docker exec zookeeper-3 zkServer.sh status

# 2. Verificar cluster RabbitMQ
docker exec rabbitmq-1 rabbitmqctl cluster_status

# 3. Verificar Kafka UI
# Abrir http://100.56.50.91:8090
```

---

## ⚠️ ALERTA DE RAM

Agregar 2 Zookeeper + 1 RabbitMQ extra suma ~900MB adicionales a la instancia t2.medium (4GB RAM).

| Servicio | RAM estimada |
|---------|-------------|
| 3 Zookeeper × 350MB | ~1.05 GB |
| 2 RabbitMQ × 200MB | ~400 MB |
| 3 Kafka brokers × 600MB | ~1.8 GB |
| MySQL + Prometheus + Grafana | ~600 MB |
| **TOTAL Docker** | **~3.85 GB** |

> ⚠️ Muy ajustado. Los microservicios Java deben correr con `-Xmx256m` para no hacer OOM.
> El SWAP de 4GB ya configurado en AWS ayuda.

---

## ⏱️ TIEMPO ESTIMADO

| Tarea | Tiempo |
|-------|--------|
| Modificar `docker-compose.yml` | 20 min |
| Actualizar `iniciar.sh` | 10 min |
| Subir a GitHub (`git add`, `git commit`, `git push`) | 5 min |
| Pull en AWS + probar | 15 min |
| **TOTAL** | **~50 min** |

---

## ✅ CHECKLIST FINAL EXAMEN

### Docker Compose:
- [ ] 3 contenedores Zookeeper corriendo (`zookeeper-1`, `zookeeper-2`, `zookeeper-3`)
- [ ] 2 contenedores RabbitMQ corriendo (`rabbitmq-1`, `rabbitmq-2`)
- [ ] 3 brokers Kafka corriendo
- [ ] Kafka UI muestra 3 brokers online

### Clusters:
- [ ] `zkServer.sh status` muestra 1 leader + 2 followers en Zookeeper
- [ ] `rabbitmqctl cluster_status` muestra 2 nodos
- [ ] RabbitMQ UI (Admin → Cluster) muestra 2 nodos

### Funcional:
- [ ] Frontend carga correctamente (login con Azure AD)
- [ ] Crear pedido funciona
- [ ] Kafka UI muestra mensajes en `pedidos.stream`
- [ ] RabbitMQ UI muestra mensajes procesados
- [ ] Logs de microservicios sin errores críticos

### Repositorio:
- [ ] `docker-compose.yml` actualizado en GitHub
- [ ] `iniciar.sh` actualizado en GitHub

---

## 🎓 CONCLUSIÓN

**Sistema 95% completo.** Solo faltan 2 ajustes de infraestructura:

1. **3 Zookeeper** (en vez de 1) → vale **15% del EFT**
2. **2 RabbitMQ en cluster** (en vez de 1) → vale **8% del EFT**

**Implementar esto te lleva de 5.7 → 7.0 en el Examen Final.**

El resto (OAuth2, JWT, Kafka, microservicios, BD Cloud, frontend, productores, consumidores, DLQs, admins) ya está **100% funcionando**.
