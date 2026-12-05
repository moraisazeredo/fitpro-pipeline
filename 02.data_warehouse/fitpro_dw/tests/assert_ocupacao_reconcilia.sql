-- R7: as horas-aluno distribuídas por hora (int_checkins_por_hora) precisam somar a duração total
-- dos check-ins de 2025 (int_checkins). Garante que nenhuma presença se perdeu ou duplicou ao quebrar
-- os check-ins por hora. Tolerância: só a parte da madrugada de 01/01/2026, descartada de propósito.
-- Zero linhas = passou.

with por_hora as (
    select sum(minutos_na_hora) as minutos from {{ ref('int_checkins_por_hora') }}
),

checkins as (
    select
        sum(duracao_minutos) as minutos,
        -- minutos que caem depois de 2025-12-31 23:59 (descartados na ocupação)
        sum(
            greatest(
                0,
                extract(epoch from
                    (data + hora_entrada + make_interval(mins => duracao_minutos)) - timestamp '2026-01-01'
                ) / 60
            )
        ) as minutos_fora_2025
    from {{ ref('int_checkins') }}
)

select p.minutos as minutos_por_hora, c.minutos - c.minutos_fora_2025 as minutos_esperados
from por_hora p
cross join checkins c
where abs(p.minutos - (c.minutos - c.minutos_fora_2025)) > 1
