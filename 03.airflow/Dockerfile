FROM astrocrpublic.azurecr.io/runtime:3.4-1

# dbt num venv isolado: evita conflito entre as dependências do dbt e as do Airflow.
# Mesmas versões do ambiente local (01.local_setup/uv.lock), para o projeto dbt se comportar igual.
RUN python -m venv dbt_venv && source dbt_venv/bin/activate && \
    pip install --no-cache-dir dbt-core==1.12.8 dbt-postgres==1.11.0 && deactivate
