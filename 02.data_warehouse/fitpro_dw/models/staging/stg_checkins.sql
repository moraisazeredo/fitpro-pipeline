with fonte as (

    select * from {{ source('raw', 'fato_checkins') }}

)

select
    id_checkin::integer                              as id_checkin,
    id_aluno::integer                                as id_aluno,
    id_unidade::integer                              as id_unidade,
    nullif(trim(data), '')::date                     as data,
    nullif(trim(hora_entrada), '')::time             as hora_entrada,
    -- validacao 2: hora_saida pode faltar; a regra fica para a ocupacao (R7)
    nullif(trim(hora_saida), '')::time               as hora_saida,
    nullif(trim(modalidade), '')::text               as modalidade
from fonte
