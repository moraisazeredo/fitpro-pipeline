with fonte as (

    select * from {{ source('raw', 'dim_calendario') }}

)

select
    nullif(trim(data), '')::date                     as data,
    ano::integer                                     as ano,
    mes::integer                                     as mes,
    nullif(trim(nome_mes), '')::text                 as nome_mes,
    trimestre::integer                               as trimestre,
    nullif(trim(dia_semana), '')::text               as dia_semana,
    case upper(trim(fim_de_semana))
        when 'S' then true
        when 'N' then false
    end                                              as fim_de_semana,
    case upper(trim(feriado))
        when 'S' then true
        when 'N' then false
    end                                              as feriado
from fonte
