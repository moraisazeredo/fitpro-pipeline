-- Duração do check-in coerente.
-- hora_saida menor que hora_entrada NÃO é erro por si só: há treinos que atravessam a meia-noite
-- (ex.: entrada 22:48, saída 00:23). Por isso a duração soma 24h quando a saída é menor que a entrada.
-- Erro = duração zero ou maior que 5 horas (nos dados, a maior duração encontrada foi 2h49).
-- Check-ins sem hora_saida (validação 2) ficam de fora: são tratados na ocupação.
{{ config(severity='warn') }}

with duracoes as (

    select
        id_checkin,
        data,
        hora_entrada,
        hora_saida,
        case
            when hora_saida >= hora_entrada then hora_saida - hora_entrada
            else hora_saida - hora_entrada + interval '24 hours'
        end as duracao
    from {{ ref('stg_checkins') }}
    where hora_saida is not null

)

select *
from duracoes
where duracao <= interval '0 minutes'
   or duracao > interval '5 hours'
