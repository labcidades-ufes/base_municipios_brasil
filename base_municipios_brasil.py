from datetime import datetime, timedelta
from airflow import DAG
from airflow.providers.docker.operators.docker import DockerOperator
import os

# Curador nominal no owner — [G-4.1]. Manter igual ao campo `curador` do metadados.yml.
default_args = {
    "owner": "Maycon Ricardo Carneiro Brendler",
    "depends_on_past": False,
    "start_date": datetime(2024, 1, 1),
    "email_on_failure": False,  # obrigatório True + "email" ao entrar em produção — [G-13.1]
    "email_on_retry": False,
    "retries": 1,
    "retry_delay": timedelta(minutes=5),
}

docker_network = os.getenv("DOCKER_NETWORK")


def docker_task(task_id, image):
    return DockerOperator(
        task_id=task_id,
        image=image,
        api_version="auto",
        auto_remove="success",
        docker_url="unix://var/run/docker.sock",
        network_mode=docker_network,
        mount_tmp_dir=False,
    )


with DAG(
    dag_id="base_municipios_brasil",
    schedule="@monthly",  # DTB é anual, mas sai em data variável; igual a periodicidade.coleta da ficha
    catchup=False,
    default_args=default_args,
    tags=["municipios", "ibge", "dtb", "referencia"],
) as dag:
    coleta            = docker_task("coleta_base_municipios_brasil", "base_municipios_brasil-coleta:latest")
    pre_processamento = docker_task("pre_processamento_base_municipios_brasil", "base_municipios_brasil-pre_processamento:latest")
    processamento     = docker_task("processamento_base_municipios_brasil", "base_municipios_brasil-processamento:latest")

    coleta >> pre_processamento >> processamento
