-- 1 linha por check-in × hora do relógio em que o aluno esteve dentro da unidade (base do R7).
--
-- Regra de ocupação: o aluno conta na hora H proporcionalmente aos minutos que passou dentro dela.
-- Ex.: check-in 05:03-06:24 -> 57 min na hora 5 (0,95 aluno) e 24 min na hora 6 (0,40 aluno).
-- Somando minutos_na_hora / 60 de todos os check-ins obtém-se a média de alunos simultâneos naquela hora,
-- que é exatamente "alunos dentro na hora". Contar 1 em cada hora tocada superestimaria a ocupação.
--
-- Check-in sem saída: usa a duração padrão da validação 2 (int_checkins.hora_saida_ajustada).
-- Treino que atravessa a meia-noite: a parte depois da meia-noite cai no dia seguinte.
-- Horas fora de 2025 (madrugada de 01/01/2026) são descartadas: o período analisado é 2025.

with checkins as (

    select
        id_checkin,
        id_unidade,
        data + hora_entrada                                        as inicio,
        data + hora_entrada + make_interval(mins => duracao_minutos) as fim
    from {{ ref('int_checkins') }}

),

horas as (

    select
        c.id_checkin,
        c.id_unidade,
        c.inicio,
        c.fim,
        h.hora_inicio
    from checkins c
    cross join lateral generate_series(
        date_trunc('hour', c.inicio),
        c.fim - interval '1 microsecond',
        interval '1 hour'
    ) as h(hora_inicio)

)

select
    id_checkin,
    id_unidade,
    hora_inicio::date                                              as data,
    extract(hour from hora_inicio)::integer                        as hora,
    (
        extract(epoch from
            least(fim, hora_inicio + interval '1 hour') - greatest(inicio, hora_inicio)
        ) / 60
    )::numeric(6,2)                                                as minutos_na_hora
from horas
where hora_inicio < timestamp '2026-01-01'
