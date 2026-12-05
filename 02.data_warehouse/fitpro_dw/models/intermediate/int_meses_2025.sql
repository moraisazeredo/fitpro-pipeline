-- 1 linha por mês de 2025, derivado da dim_calendario (12 linhas).
-- Base (spine) para garantir que todo mês apareça nas tabelas de consumo, mesmo sem movimento.

select
    to_char(date_trunc('month', data), 'YYYY-MM')       as competencia,
    date_trunc('month', data)::date                      as inicio_mes,
    max(data)                                            as fim_mes,
    count(*)                                             as dias_no_mes
from {{ ref('stg_calendario') }}
group by 1, 2
