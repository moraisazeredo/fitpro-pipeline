with fonte as (

    select * from {{ source('raw', 'dim_aluno') }}

)

select
    id_aluno::integer                                as id_aluno,
    nullif(trim(nome_aluno), '')::text               as nome_aluno,
    nullif(upper(trim(sexo)), '')::text              as sexo,
    nullif(trim(data_nascimento), '')::date          as data_nascimento,
    nullif(trim(bairro), '')::text                   as bairro,
    nullif(trim(data_matricula), '')::date           as data_matricula,
    id_plano::integer                                as id_plano,
    id_unidade_origem::integer                       as id_unidade_origem,
    nullif(trim(objetivo), '')::text                 as objetivo,
    -- validacao 3: data_cancelamento nula = contrato ativo
    nullif(trim(data_cancelamento), '')::date        as data_cancelamento,
    nullif(trim(status), '')::text                   as status
from fonte
