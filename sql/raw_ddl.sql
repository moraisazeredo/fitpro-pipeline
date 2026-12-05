create schema if not exists raw;

create table if not exists raw.dim_unidade (
    id_unidade BIGINT,
    nome_unidade VARCHAR(100),
    cidade VARCHAR(100),
    area_m2 BIGINT,
    capacidade_simultanea BIGINT,
    data_inauguracao TEXT,
    possui_piscina VARCHAR(100)
);

CREATE TABLE IF NOT EXISTS RAW.dim_plano (
    id_plano BIGINT,
    nome_plano VARCHAR(100),
    valor_mensal DECIMAL(10,2),
    fidelidade_meses BIGINT,
    acesso_todas_unidades VARCHAR(50),
    inclui_aulas_coletivas VARCHAR(50)
);

CREATE TABLE IF NOT EXISTS RAW.dim_aluno (
    id_aluno BIGINT,
    nome_aluno VARCHAR(100),
    sexo VARCHAR(10),
    data_nascimento TEXT,
    bairro VARCHAR(100),
    data_matricula TEXT,
    id_plano BIGINT,
    id_unidade_origem BIGINT,
    objetivo VARCHAR(100),
    data_cancelamento TEXT,
    status VARCHAR(10)
);

CREATE TABLE IF NOT EXISTS RAW.dim_calendario (
    data TEXT,
    ano BIGINT,
    MES BIGINT,
    nome_mes VARCHAR(20),
    trimestre BIGINT,
    dia_semana VARCHAR(20),
    fim_de_semana VARCHAR(20),
    feriado VARCHAR(10)
);

CREATE TABLE IF NOT EXISTS RAW.fato_checkins (
    id_checkin BIGINT,
    id_aluno BIGINT,
    id_unidade BIGINT,
    data TEXT,
    hora_entrada TEXT,
    hora_saida TEXT,
    modalidade VARCHAR(50)
);

CREATE TABLE IF NOT EXISTS RAW.fato_pagamentos (
    id_pagamento BIGINT,
    id_aluno BIGINT,
    competencia VARCHAR(40),
    data_vencimento TEXT,
    data_pagamento TEXT,
    valor DECIMAL(10,2),
    status_pagamento VARCHAR(30),
    metodo VARCHAR(30)
);