# Dicionário de dados — base_municipios_brasil

Dicionário das tabelas silver e gold, conforme a §7.2 da
[Governança de Dados](https://github.com/labcidades-ufes/datalake/wiki/Governanca-de-Dados#72-dicionário-de-dados).
Nenhuma coluna carrega dado pessoal. Todos os códigos são gravados como texto, para
preservar zeros à esquerda.

Alterar nome, tipo ou significado de uma coluna é **ruptura de contrato** e exige aviso de
30 dias aos consumidores listados em `metadados.yml` ([G-14.1]).

---

## silver — `silver/base_municipios_brasil/silver_municipios_<AAAAMMDD>.parquet`

Granularidade: um registro por município da DTB. Chave: `cod_ibge_7`.

| Coluna | Tipo | Nulo | Domínio / unidade | Descrição |
| --- | --- | --- | --- | --- |
| `cod_uf` | texto | não | 2 dígitos | Código IBGE da UF (coluna `UF` da DTB). |
| `nome_uf` | texto | não | — | Nome da UF por extenso, como publicado (`Nome_UF`). |
| `sigla_uf` | texto | não | 27 siglas | **Derivada** de `cod_uf` por tabela fixa no pré-processamento. A DTB não traz a sigla. |
| `cod_municipio` | texto | não | 5 dígitos | Código do município sem o prefixo da UF (`Município`). |
| `cod_ibge_7` | texto | não | 7 dígitos | Código IBGE completo do município (`Código Município Completo`). Único na tabela; os 2 primeiros dígitos são o `cod_uf`. |
| `nome_municipio_original` | texto | não | — | Nome do município como publicado (`Nome_Município`). |
| `cod_regiao_intermediaria` | texto | sim | 4 dígitos | Código da Região Geográfica Intermediária. |
| `nome_regiao_intermediaria` | texto | sim | — | Nome da Região Geográfica Intermediária, como publicado. |
| `cod_regiao_imediata` | texto | sim | 6 dígitos | Código da Região Geográfica Imediata. |
| `nome_regiao_imediata` | texto | sim | — | Nome da Região Geográfica Imediata, como publicado. |
| `ano_dtb` | texto | não | ano | Ano da DTB coletada. |
| `data_coleta` | texto | não | `AAAAMMDD` | Data da execução da coleta. |

## gold — `gold/base_municipios_brasil/gold_municipios_<AAAAMMDD>.parquet`

Granularidade: um registro por município. Chave: `cod_ibge_7`. Ordenada por `cod_ibge_7`.

| Coluna | Tipo | Nulo | Domínio / unidade | Descrição |
| --- | --- | --- | --- | --- |
| `cod_uf` | texto | não | 2 dígitos | Igual à silver. |
| `sigla_uf` | texto | não | 27 siglas | Igual à silver. |
| `nome_uf` | texto | não | — | Igual à silver (grafia original). |
| `cod_municipio` | texto | não | 5 dígitos | Igual à silver. |
| `cod_ibge_7` | texto | não | 7 dígitos | Igual à silver. Chave para joins com outras bases. |
| `nome_municipio` | texto | não | maiúsculas, sem acento | **Derivada:** `nome_municipio_original` → transliteração Latin-ASCII → maiúsculas → espaços colapsados. Para joins por nome. |
| `nome_municipio_original` | texto | não | — | Igual à silver. |
| `cod_regiao_intermediaria` | texto | sim | 4 dígitos | Igual à silver. |
| `nome_regiao_intermediaria` | texto | sim | maiúsculas, sem acento | **Derivada**, mesma regra de `nome_municipio`. |
| `cod_regiao_imediata` | texto | sim | 6 dígitos | Igual à silver. |
| `nome_regiao_imediata` | texto | sim | maiúsculas, sem acento | **Derivada**, mesma regra de `nome_municipio`. |
| `ano_dtb` | texto | não | ano | Igual à silver. |
