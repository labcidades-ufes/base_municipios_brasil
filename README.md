# base_municipios_brasil

Pipeline de coleta e padronização da Divisão Territorial Brasileira (DTB) mais recente,
publicada pelo IBGE. Produz a base oficial de municípios brasileiros com código IBGE de
7 dígitos, UF e regiões geográficas intermediária e imediata.

Submódulo do [Data Lake do Lab Cidades UFES](https://github.com/labcidades-ufes/datalake),
montado em `dags/base_municipios_brasil/`. Instalação, build e convenções estão na
[Wiki do Data Lake](https://github.com/labcidades-ufes/datalake/wiki).

| | |
| --- | --- |
| **Ficha da base** | [`metadados.yml`](metadados.yml): curador, estado, classificação, regras de qualidade, dependências e limitações |
| **Dicionário de dados** | [`docs/dicionario.md`](docs/dicionario.md) |
| **DAG** | `base_municipios_brasil` |
| **Estado** | homologação |
| **Classificação** | pública (todas as camadas) |

## Estrutura

```
base_municipios_brasil/
├── base_municipios_brasil.py       # DAG do Airflow
├── metadados.yml                   # ficha da base (Governança §7.1)
├── docs/dicionario.md              # dicionário silver e gold (Governança §7.2)
├── coleta/                         # geoftp do IBGE (HTTP) → bronze
│   ├── Dockerfile
│   └── coleta_municipios.R
├── pre_processamento/              # bronze → silver + portão de qualidade
│   ├── Dockerfile
│   └── pre_processamento_municipios.R
└── processamento/                  # silver → gold
    ├── Dockerfile
    └── processamento_municipios.R
```

As imagens geradas pelo `make build-dags` são `base_municipios_brasil-coleta`,
`base_municipios_brasil-pre_processamento` e `base_municipios_brasil-processamento`,
todas derivadas de `utils-r_duckdb` (ver [Sistema de Build](https://github.com/labcidades-ufes/datalake/wiki/Sistema-de-Build)).

## Fluxo e saídas

| Etapa | Task | Saída no MinIO |
| --- | --- | --- |
| Coleta | `coleta_base_municipios_brasil` | `bronze/base_municipios_brasil/raw_municipios_<AAAAMMDD>.parquet` |
| Pré-processamento | `pre_processamento_base_municipios_brasil` | `silver/base_municipios_brasil/silver_municipios_<AAAAMMDD>.parquet` |
| Processamento | `processamento_base_municipios_brasil` | `gold/base_municipios_brasil/gold_municipios_<AAAAMMDD>.parquet` |

- **Bronze**: planilha de municípios da DTB, com todas as colunas originais como texto e
  metadados de coleta (`ano_dtb`, `data_coleta`).
- **Silver**: colunas explícitas no schema padrão, `sigla_uf` derivada de `cod_uf`, linhas
  de rodapé removidas e portão de qualidade aplicado.
- **Gold**: nomes padronizados em maiúsculas sem acento, grafia original preservada,
  ordenada por `cod_ibge_7`.

## Detecção automática de versão

A coleta testa, do ano corrente para trás (janela de 6 anos), a existência de
`DTB_<ano>.zip` por requisição HEAD no geoftp do IBGE (HTTP) e baixa o mais recente. Não é preciso
atualizar URLs quando o IBGE publica uma nova DTB.

## Portão de qualidade

O pré-processamento interrompe a DAG (`quit(status = 1)`) se qualquer verificação falhar,
conforme `[G-8.1]`. As regras e suas justificativas estão em `metadados.yml` → `qualidade`:
27 UFs presentes, pelo menos 5.500 municípios, todo `cod_uf` com sigla mapeada,
`cod_ibge_7` com 7 dígitos e prefixo igual ao `cod_uf`, e `cod_ibge_7` único.

## Sigla da UF

A planilha da DTB traz o código e o **nome** da UF, mas não a sigla. A `sigla_uf` é
derivada de `cod_uf` por uma tabela fixa no pré-processamento (`SIGLA_POR_COD_UF`), e o
nome por extenso fica em `nome_uf`.

## Fonte oficial

[FTP DTB — IBGE](https://geoftp.ibge.gov.br/organizacao_do_territorio/estrutura_territorial/divisao_territorial/)
