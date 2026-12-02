#!/usr/bin/env Rscript
# ==============================================================================
# PRÉ-PROCESSAMENTO — BASE MUNICÍPIOS BRASIL (Silver)
# Lê bronze, padroniza o schema e aplica o portão de qualidade da silver.
# Qualquer verificação que falhe encerra com quit(status = 1) — [G-8.1].
# Limiares declarados em metadados.yml (qualidade) — [G-8.2].
# Entrada:  bronze/base_municipios_brasil/raw_municipios_YYYYMMDD.parquet
# Saída:    silver/base_municipios_brasil/silver_municipios_YYYYMMDD.parquet
# ==============================================================================
library(dplyr)
library(stringr)
library(glue)
source("utils.R")
Sys.setlocale("LC_ALL", "C.UTF-8")

# Sigla da UF a partir do código IBGE da UF. A planilha do DTB só traz o nome do
# estado (coluna Nome_UF), então a sigla vem deste mapa.
SIGLA_POR_COD_UF <- c(
  "11" = "RO", "12" = "AC", "13" = "AM", "14" = "RR", "15" = "PA", "16" = "AP",
  "17" = "TO", "21" = "MA", "22" = "PI", "23" = "CE", "24" = "RN", "25" = "PB",
  "26" = "PE", "27" = "AL", "28" = "SE", "29" = "BA", "31" = "MG", "32" = "ES",
  "33" = "RJ", "35" = "SP", "41" = "PR", "42" = "SC", "43" = "RS", "50" = "MS",
  "51" = "MT", "52" = "GO", "53" = "DF"
)

MIN_MUNICIPIOS <- 5500   # Brasil tem ~5.570 municípios; ver metadados.yml

# ------------------------------------------------------------------------------
# 1. LEITURA DO BRONZE
# ------------------------------------------------------------------------------
read_from_minio_duckdb <- function() {
  cat("[PRE_PROCESSAMENTO] Lendo bronze...\n")
  tryCatch({
    dados <- read_latest_parquet_from_minio("bronze/base_municipios_brasil/")
    if (is.null(dados)) stop("Nenhum arquivo bronze encontrado em bronze/base_municipios_brasil/.")
    dados
  }, error = function(e) {
    cat("[PRE_PROCESSAMENTO] Erro ao ler bronze:", conditionMessage(e), "\n")
    quit(status = 1)
  })
}

# ------------------------------------------------------------------------------
# 2. PADRONIZAÇÃO
# ------------------------------------------------------------------------------
process_data <- function(data) {
  tryCatch({
    cat(glue("[PRE_PROCESSAMENTO] {nrow(data)} linhas recebidas do bronze.\n"))

    # Colunas explícitas: a silver tem esquema estável, independente de colunas
    # extras que a planilha do DTB traga em cada ano. Coluna ausente aqui =
    # mudança de layout da fonte — §8.3.
    registros <- as_tibble(data) |>
      transmute(
        cod_uf                    = UF,
        nome_uf                   = Nome_UF,
        cod_municipio             = `Município`,
        cod_ibge_7                = `Código Município Completo`,
        nome_municipio_original   = `Nome_Município`,
        cod_regiao_intermediaria  = `Região Geográfica Intermediária`,
        nome_regiao_intermediaria = `Nome Região Geográfica Intermediária`,
        cod_regiao_imediata       = `Região Geográfica Imediata`,
        nome_regiao_imediata      = `Nome Região Geográfica Imediata`,
        ano_dtb                   = ano_dtb,
        data_coleta               = data_coleta
      ) |>
      mutate(across(everything(), ~ dplyr::na_if(trimws(as.character(.x)), ""))) |>
      # Remove linhas de rodapé/nota da planilha (sem código de município)
      filter(!is.na(cod_ibge_7), !is.na(cod_municipio)) |>
      mutate(sigla_uf = unname(SIGLA_POR_COD_UF[cod_uf]), .after = nome_uf)

    cat(glue("[PRE_PROCESSAMENTO] {nrow(data) - nrow(registros)} linhas sem código descartadas (rodapé da planilha).\n"))
    registros
  }, error = function(e) {
    cat("[PRE_PROCESSAMENTO] Erro:", conditionMessage(e), "\n")
    quit(status = 1)
  })
}

# ------------------------------------------------------------------------------
# 3. PORTÃO DE QUALIDADE (silver)
# ------------------------------------------------------------------------------
validate_data <- function(registros) {
  falhas <- character(0)

  # Conformidade: todo cod_uf tem sigla mapeada
  sem_sigla <- sort(unique(registros$cod_uf[is.na(registros$sigla_uf)]))
  if (length(sem_sigla) > 0) {
    falhas <- c(falhas, glue("cod_uf sem sigla mapeada: {paste(sem_sigla, collapse = ', ')}"))
  }

  # Completude: as 27 UFs presentes
  ufs_faltando <- setdiff(unname(SIGLA_POR_COD_UF), unique(registros$sigla_uf))
  if (length(ufs_faltando) > 0) {
    falhas <- c(falhas, glue("UFs ausentes: {paste(ufs_faltando, collapse = ', ')}"))
  }

  # Completude: volume mínimo de municípios
  if (nrow(registros) < MIN_MUNICIPIOS) {
    falhas <- c(falhas, glue("apenas {nrow(registros)} municípios (mínimo {MIN_MUNICIPIOS})"))
  }

  # Conformidade: cod_ibge_7 com 7 dígitos
  invalidos <- registros |> filter(!str_detect(cod_ibge_7, "^[0-9]{7}$"))
  if (nrow(invalidos) > 0) {
    falhas <- c(falhas, glue("{nrow(invalidos)} cod_ibge_7 fora do padrão de 7 dígitos"))
    print(invalidos |> select(cod_ibge_7, nome_municipio_original, sigla_uf) |> head(10))
  }

  # Conformidade: os 2 primeiros dígitos do cod_ibge_7 são o cod_uf
  incoerentes <- registros |> filter(substr(cod_ibge_7, 1, 2) != cod_uf)
  if (nrow(incoerentes) > 0) {
    falhas <- c(falhas, glue("{nrow(incoerentes)} cod_ibge_7 incoerentes com cod_uf"))
    print(incoerentes |> select(cod_uf, cod_ibge_7, nome_municipio_original) |> head(10))
  }

  # Unicidade: cod_ibge_7 é a chave declarada
  duplicatas <- registros |> count(cod_ibge_7) |> filter(n > 1)
  if (nrow(duplicatas) > 0) {
    falhas <- c(falhas, glue("{nrow(duplicatas)} cod_ibge_7 duplicados"))
    print(head(duplicatas, 10))
  }

  if (length(falhas) > 0) {
    cat("[PRE_PROCESSAMENTO] Portão de qualidade REPROVADO:\n")
    cat(paste0("  - ", falhas, "\n"), sep = "")
    quit(status = 1)
  }

  cat(glue("[PRE_PROCESSAMENTO] Portão de qualidade OK: {nrow(registros)} municípios | ",
           "{n_distinct(registros$sigla_uf)}/27 UFs\n"))
  invisible(registros)
}

# ------------------------------------------------------------------------------
# 4. SALVAR SILVER
# ------------------------------------------------------------------------------
save_to_minio_duckdb <- function(data) {
  tryCatch({
    filepath <- sprintf("silver/base_municipios_brasil/silver_municipios_%s.parquet", format(Sys.time(), "%Y%m%d"))
    cat(glue("[PRE_PROCESSAMENTO] Salvando em: {filepath}\n"))
    write_parquet_to_minio(data, filepath)
    filepath
  }, error = function(e) {
    cat("[PRE_PROCESSAMENTO] Erro ao salvar:", conditionMessage(e), "\n")
    quit(status = 1)
  })
}

bronze <- read_from_minio_duckdb()
silver <- process_data(bronze)
validate_data(silver)
saida  <- save_to_minio_duckdb(silver)
cat("[PRE_PROCESSAMENTO] Finalizado:", saida, "\n")
