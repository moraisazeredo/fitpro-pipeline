with fonte as (

    select * from {{ source('raw', 'dim_unidade') }}

)

select
    id_unidade::integer                              as id_unidade,
    nullif(trim(nome_unidade), '')::text             as nome_unidade,
    nullif(trim(cidade), '')::text                   as cidade,
    area_m2::integer                                 as area_m2,
    capacidade_simultanea::integer                   as capacidade_simultanea,
    nullif(trim(data_inauguracao), '')::date         as data_inauguracao,
    case upper(trim(possui_piscina))
        when 'S' then true
        when 'N' then false
    end                                              as possui_piscina
from fonte