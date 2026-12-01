# ============================================================
# FUNÇÕES QUE O APP USA
# ============================================================

library(DBI)
library(RSQLite)
library(xml2)


# ------------------------------------------------------------
# Ler os artigos do currículo Lattes (XML)
# ------------------------------------------------------------
ler_lattes <- function(arquivo, nome) {

  # Se for .zip, extrai o XML de dentro
  if (grepl("\\.zip$", nome, ignore.case = TRUE)) {
    extraidos <- unzip(arquivo, exdir = tempdir())
    xmls <- extraidos[grepl("\\.xml$", extraidos, ignore.case = TRUE)]
    if (length(xmls) == 0) stop("O arquivo ZIP não contém um XML.")
    arquivo <- file.path(tempdir(), xmls[1])
  }

  extensao <- tolower(tools::file_ext(nome))

  # ----------------------------------------------------------
  # Arquivo HTML exportado pelo sistema Lattes
  # ----------------------------------------------------------
  if (extensao %in% c("html", "htm")) {

    pagina <- read_html(arquivo, encoding = "ISO-8859-1")

    # No HTML do Lattes, cada artigo está em uma div
    # class="artigo-completo", dentro de #artigos-completos.
    nos <- xml_find_all(
      pagina,
      "//*[@id='artigos-completos']//div[contains(
        concat(' ', normalize-space(@class), ' '),
        ' artigo-completo '
      )]"
    )

    if (length(nos) == 0) {
      stop("Não encontrei artigos completos publicados em periódicos neste HTML.")
    }

    extrair_artigo_html <- function(no) {
      transform <- xml_find_first(no, ".//span[contains(
        concat(' ', normalize-space(@class), ' '), ' transform '
      )]")

      if (inherits(transform, "xml_missing")) {
        return(data.frame(ano = NA_real_, titulo = NA_character_,
                          revista = NA_character_, issn = NA_character_))
      }

      ano_no <- xml_find_first(transform,
        ".//span[@data-tipo-ordenacao='ano']")
      ano <- if (inherits(ano_no, "xml_missing")) NA_real_ else
        suppressWarnings(as.numeric(xml_text(ano_no)))

      # O ISSN aparece no HTML como atributo data-issn da imagem JCR.
      issn_no <- xml_find_first(transform, ".//img[@data-issn]")
      issn <- if (inherits(issn_no, "xml_missing")) NA_character_ else
        xml_attr(issn_no, "data-issn")

      texto <- xml_text(transform)
      texto <- gsub("[[:space:]]+", " ", texto)
      texto <- trimws(texto)

      # Remove número do item, autores e ano. O separador " . "
      # marca o início do título no formato de referência do Lattes.
      if (!is.na(ano)) {
        pos_ano <- regexpr(as.character(ano), texto, fixed = TRUE)[1]
        if (pos_ano > 0) texto <- substring(texto, pos_ano + nchar(ano))
      }
      pos_titulo <- regexpr(" \\. ", texto, perl = TRUE)[1]
      if (pos_titulo > 0) {
        texto <- substring(texto, pos_titulo + 3)
      } else {
        texto <- ""
      }

      # A referência costuma terminar o trecho bibliográfico com
      # ", v. ...". O último ". " antes desse trecho separa título e revista.
      padrao <- regexec("^(.*)\\. (.*),[[:space:]]*v\\.", texto, perl = TRUE)
      partes <- regmatches(texto, padrao)[[1]]

      if (length(partes) == 3) {
        titulo <- trimws(partes[2])
        revista <- trimws(partes[3])
      } else {
        titulo <- NA_character_
        revista <- NA_character_
      }

      data.frame(
        ano = ano,
        titulo = titulo,
        revista = revista,
        issn = issn,
        stringsAsFactors = FALSE
      )
    }

    artigos <- do.call(rbind, lapply(nos, extrair_artigo_html))
    rownames(artigos) <- NULL
    return(artigos)
  }

  # ----------------------------------------------------------
  # XML original do Currículo Lattes
  # ----------------------------------------------------------
  curriculo <- read_xml(arquivo)

  if (xml_name(curriculo) != "CURRICULO-VITAE") {
    stop("Não é o XML do Lattes")
  }

  basicos <- xml_find_all(curriculo, "//ARTIGO-PUBLICADO/DADOS-BASICOS-DO-ARTIGO")
  detalhes <- xml_find_all(curriculo, "//ARTIGO-PUBLICADO/DETALHAMENTO-DO-ARTIGO")

  artigos <- data.frame(
    ano = as.numeric(xml_attr(basicos, "ANO-DO-ARTIGO")),
    titulo = xml_attr(basicos, "TITULO-DO-ARTIGO"),
    revista = xml_attr(detalhes, "TITULO-DO-PERIODICO-OU-REVISTA"),
    issn = xml_attr(detalhes, "ISSN"),
    stringsAsFactors = FALSE
  )

  # Apaga o XML extraído do ZIP
  if (grepl("\\.zip$", nome, ignore.case = TRUE)) {
    unlink(arquivo)
  }

  artigos
}

# ------------------------------------------------------------
# Calcular a nota de cada artigo
# ------------------------------------------------------------
calcular_notas <- function(con, artigos, ano_inicio, ano_fim) {

  # Os artigos vão para uma tabela TEMPORÁRIA, que some quando o app fecha
  dbWriteTable(con, "artigos", artigos, temporary = TRUE, overwrite = TRUE)

  # Tira o hífen do ISSN para ficar igual ao do banco (0101-3157 -> 01013157)
  dbExecute(con, "UPDATE artigos SET issn = REPLACE(issn, '-', '')")

  # Junta cada artigo com a revista pelo ISSN e pega a nota da revista.
  # Só entram os artigos do período.
  dbExecute(con, "DELETE FROM notas")
  dbExecute(con, "
    INSERT INTO notas (ano, titulo, revista, issn, nota)
    SELECT artigos.ano, artigos.titulo, artigos.revista, artigos.issn, MAX(revistas.nota)
    FROM artigos
    LEFT JOIN issn ON issn.issn = artigos.issn
    LEFT JOIN revistas ON revistas.Sourceid = issn.Sourceid
    WHERE artigos.ano >= ? AND artigos.ano <= ?
    GROUP BY artigos.rowid
  ", params = list(ano_inicio, ano_fim))

  # Escreve a situação de cada artigo
  dbExecute(con, "UPDATE notas SET situacao = 'Válido'")
  dbExecute(con, "UPDATE notas SET situacao = 'Nota abaixo de 0,25' WHERE nota < 0.25")
  dbExecute(con, "UPDATE notas SET situacao = 'Revista não está no SCImago' WHERE nota IS NULL")
  dbExecute(con, "UPDATE notas SET situacao = 'Sem ISSN no currículo' WHERE issn = '' OR issn IS NULL")
}
