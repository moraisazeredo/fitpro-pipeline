# 03.airflow

Projeto Astro (Airflow 3 + Cosmos) que orquestra o pipeline FitPro:
`validar_arquivos` → `carregar_raw` → `dbt_fitpro` (1 task por modelo e teste do dbt) → `exportar_consumo`.

- DAG: `dags/fitpro_pipeline.py`
- dbt num venv isolado dentro da imagem: `Dockerfile`
- Volumes (projeto dbt, CSVs, DDL e exports): `docker-compose.override.yml`
- Conexão com o Postgres do projeto: `.env` (copie de `.env.example` e use a senha do `01.local_setup/.env`)

```powershell
Copy-Item .env.example .env
astro dev start
astro dev parse
astro dev run dags test fitpro_pipeline
astro dev stop
```

Como rodar o projeto inteiro: veja o README na raiz do repositório.
