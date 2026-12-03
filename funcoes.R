
# FUNÇÕES USADAS NO APP #

library(DBI)
library(RSQLite)
library(xml2)


# Ler os artigos do currículo Lattes (XML)

ler_lattes <- function(arquivo, nome) {

  # Se for .zip, extrai o XML de dentro
  if (grepl("\\.zip$", nome, ignore.case = TRUE)) {
    extraidos <- unzip(arquivo, exdir = tempdir())
    xmls <- extraidos[grepl("\\.xml$", extraidos, ignore.case = TRUE)]
    if (length(xmls) == 0) stop("O arquivo ZIP não contém um XML.")
    arquivo <- xmls[1] # o unzip já devolve o caminho completo do arquivo
  }

  extensao <- tolower(tools::file_ext(nome))

  # Arquivo HTML salvo do site novo do Lattes (busca-cv-lattes.cnpq.br).
  # Para salvar: abrir o currículo, clicar em "Expandir todas as seções",
  # apertar Ctrl+S e escolher "Página da Web, completa".
  if (extensao %in% c("html", "htm")) {

    pagina <- read_html(arquivo)

    # Cada artigo é um <li> com "artigos-completos-publicados-em-periodicos" no id
    itens <- xml_find_all(pagina, "//li[contains(@id, 'artigos-completos-publicados-em-periodicos')]")

    if (length(itens) == 0) {
      stop("Não encontrei artigos neste HTML. Salve a página com 'Página da Web, completa'.")
    }

    artigos <- data.frame(ano = numeric(), titulo = character(),
                          revista = character(), issn = character())

    for (item in itens) {
      partes <- xml_find_all(item, "./p/span")   # autores, título, revista e ano
      texto <- xml_text(xml_find_first(item, "./p"))

      # O ano é o último ano que aparece na referência (", 2026.")
      anos <- regmatches(texto, gregexpr("(19|20)[0-9]{2}", texto))[[1]]

      # O ISSN fica na caixinha do JCR: "Empirical Economics (03777332)".
      # Revista sem JCR não tem a caixinha, e o artigo fica sem ISSN.
      caixinha <- xml_text(xml_find_first(item, ".//div[@class='tooltip-text']"))
      issn <- regmatches(caixinha, regexpr("[0-9]{7}[0-9Xx]", caixinha))

      artigos[nrow(artigos) + 1, ] <- list(
        as.numeric(tail(anos, 1)),
        trimws(xml_text(partes[2])),
        trimws(xml_text(xml_find_first(partes[3], "./span"))),
        if (length(issn) == 0) NA else issn
      )
    }

    return(artigos)
  }

  # XML original do Currículo Lattes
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

# Calcular a nota de cada artigo

calcular_notas <- function(con, artigos, ano_inicio, ano_fim) {

  # Os artigos vão para uma tabela temporária, que some quando o app fecha
  dbWriteTable(con, "artigos", artigos, temporary = TRUE, overwrite = TRUE)

  # Tira o hífen do ISSN para ficar igual ao do banco 
  dbExecute(con, "UPDATE artigos SET issn = UPPER(REPLACE(issn, '-', ''))")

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
