
# 2ª ETAPA: O APP #

library(shiny)
library(bslib)   # tema e componentes visuais (cartões, caixas de número)
library(ggplot2)
source("funcoes.R")

# A senha fica no arquivo .Renviron, que não vai para o GitHub
readRenviron(".Renviron")
senha_certa <- Sys.getenv("SIMULADOR_SENHA")

# Lista das áreas, para a aba Histórico
con <- dbConnect(SQLite(), "dados/simulador.sqlite")
lista_areas <- dbGetQuery(con, "SELECT DISTINCT area FROM percentis ORDER BY area")$area
dbDisconnect(con)


# Visual #

# Cores da Unicamp (o vermelho foi tirado das logos)
preto <- "#1D1D1B"
vermelho <- "#D7191F"

# Tema do app: cores, fonte e cantos arredondados
tema <- bs_theme(
  version = 5,
  primary = preto,
  danger = vermelho,
  base_font = font_google("Inter", local = FALSE),
  "border-radius" = "0.6rem"
)

# Faixa vermelha embaixo da barra do topo e cor dos ícones
tema <- bs_add_rules(tema, "
  .navbar { border-bottom: 4px solid #D7191F; }
  .text-unicamp { color: #D7191F; }
  .bslib-value-box .value-box-value { font-size: 1.5rem !important; }
  tr:has(.destaque) > td { --bs-table-bg: #FCE4E4; font-weight: 500; }
")

# Caixa de número (pontuação, mínimo, resultado): baixinha, com o ícone pequeno no título
caixa <- function(titulo, valor, icone, cor) {
  value_box(span(icon(icone), " ", titulo), valor, theme = cor)
}

# Logos: ficam na pasta "logos"; o addResourcePath deixa o app usar essa pasta
addResourcePath("logos", "logos")
logos <- function(altura) {
  span(img(src = "logos/logo_unicamp.png", height = altura),
       img(src = "logos/logo_imecc.png", height = altura * 0.85, class = "ms-2"))
}
nome_app <- "Simulador PPGE"

# Número com vírgula (0.824 -> "0,824"); vazio vira "—"
virgula <- function(x) {
  ifelse(is.na(x), "—", formatC(x, format = "f", digits = 3, decimal.mark = ","))
}

# Deixa a tabela pronta para a tela: nomes em português e nota com vírgula
tabela_tela <- function(tabela) {
  if ("nota" %in% names(tabela)) tabela$nota <- virgula(tabela$nota)
  nomes <- c(ano = "Ano", revista = "Revista", titulo = "Artigo", nota = "Nota",
             situacao = "Situação", tipo = "Tipo", inicio = "Início", fim = "Fim",
             percentil = "Percentil")
  names(tabela) <- nomes[names(tabela)]
  tabela
}


# Telas #

tela_login <- div(
  style = "max-width: 400px; margin: 12vh auto;",
  card(
    card_body(
      div(logos(60), class = "text-center mb-2"),
      h3(nome_app, class = "text-center mb-0"),
      p("Credenciamento docente · IMECC · Unicamp", class = "text-center text-unicamp"),
      p("Acesso restrito aos docentes do programa.", class = "text-muted"),
      passwordInput("senha", "Senha", width = "100%"),
      actionButton("entrar", "Entrar", class = "btn-primary w-100"),
      textOutput("erro")
    )
  )
)

# Cartão com uma regra da aba Início
regra <- function(icone, titulo, texto) {
  card(card_body(h5(icon(icone, class = "text-unicamp"), " ", titulo), p(texto)))
}

tela_simulador <- navset_bar(
  title = span(logos(36), span(nome_app, class = "ms-3 fw-semibold")),
  navbar_options = navbar_options(bg = "white", theme = "light"),

  nav_panel("Início", icon = icon("house"),
    h2(nome_app, class = "mt-3"),
    p("Calcule a pontuação da sua produção científica conforme os critérios do PPGE.",
      class = "lead text-muted"),
    layout_column_wrap(
      width = 1/4,
      regra("star", "Nota do artigo",
            "É o maior percentil da revista entre 2022 e 2025, segundo o SCImago."),
      regra("calendar", "Período",
            "Contam os artigos do período de avaliação. Os dias de afastamento fazem o início voltar."),
      regra("ban", "Não pontuam",
            "Nota abaixo de 0,25, revista fora do SCImago e artigo sem ISSN."),
      regra("trophy", "Mínimo",
            "A soma dos 4 melhores artigos precisa ser 1,25 ou mais.")
    ),
    card(card_body(p(icon("lock"), strong(" Privacidade:"),
      "o currículo é usado só para o cálculo e é apagado quando você fecha o simulador.")))
  ),

  nav_panel("Calcular", icon = icon("calculator"),
    layout_sidebar(
      sidebar = sidebar(
        width = 340,
        textInput("nome", "Seu nome"),
        dateRangeInput("periodo", "Período de avaliação", start = "2022-01-01", end = "2025-12-31",
                       format = "dd/mm/yyyy", separator = "até", language = "pt-BR"),
        h6("Afastamentos"),
        dateRangeInput("afastamento", NULL, format = "dd/mm/yyyy", separator = "até", language = "pt-BR"),
        div(actionButton("adicionar_afastamento", "Adicionar", icon = icon("plus"), class = "btn-sm"),
            actionButton("limpar_afastamentos", "Limpar", class = "btn-sm")),
        tableOutput("lista_afastamentos"),
        fileInput("lattes", "Currículo Lattes (.zip, .xml ou .html)", accept = c(".zip", ".xml", ".html", ".htm"),
                  buttonLabel = "Escolher", placeholder = "Nenhum arquivo"),
        tags$small(
          a("Como baixar o XML", target = "_blank",
            href = "https://www2.ufjf.br/propp/2024/11/13/como-gerar-o-arquivo-xml-do-curriculo-lattes/"),
          " · ",
          a("Como salvar o HTML", target = "_blank", href = "https://m270324-sudo.github.io/pages/"),
          p(class = "text-muted mt-1",
            "No HTML, o ISSN só aparece para revistas com JCR; artigos em revistas sem JCR ficam sem nota. ",
            "Para o cálculo completo, prefira o XML.")
        ),
        actionButton("calcular", "Calcular", icon = icon("play"), class = "btn-primary")
      ),
      layout_column_wrap(
        width = 1/3,
        caixa("Pontuação", textOutput("pontuacao"), "star", "primary"),
        caixa("Mínimo", "1,250", "flag-checkered", "light"),
        uiOutput("caixa_resultado")
      ),
      p(textOutput("periodo_texto"), class = "text-muted"),
      card(card_header("Os 4 melhores artigos"), tableOutput("melhores")),
      card(card_header("Todos os artigos do período"), tableOutput("todos")),
      div(downloadButton("baixar", "Baixar relatório em PDF", class = "btn-outline-primary"))
    )
  ),

  nav_panel("Simulação", icon = icon("flask"),
    layout_sidebar(
      sidebar = sidebar(
        width = 340,
        p("Procure uma revista e veja como um artigo novo nela mudaria a sua pontuação."),
        textInput("busca", "Nome ou ISSN da revista"),
        selectInput("busca_area", "Área (opcional)", choices = c("Todas as áreas" = "", lista_areas)),
        actionButton("buscar", "Buscar", icon = icon("magnifying-glass")),
        selectInput("revista_escolhida", "Revista", choices = NULL, width = "100%"),
        div(class = "d-flex gap-3",
            actionButton("adicionar", "Adicionar artigo", icon = icon("plus"), class = "btn-primary"),
            actionButton("limpar", "Limpar"))
      ),
      layout_column_wrap(
        width = 1/2, fill = FALSE,
        caixa("Pontuação atual", textOutput("pontuacao_atual"), "star", "light"),
        caixa("Com a simulação", textOutput("simulacao_texto"), "flask",
              value_box_theme(bg = vermelho, fg = "white"))
      ),
      card(card_header("Os 4 melhores artigos com a simulação"), tableOutput("simulacao"))
    )
  ),

  nav_panel("Histórico por área", icon = icon("chart-line"),
    layout_sidebar(
      sidebar = sidebar(
        width = 340,
        selectInput("area", "Área", choices = lista_areas),
        selectInput("revistas_grafico", "Revistas no gráfico", choices = NULL, multiple = TRUE)
      ),
      card(card_header("Percentil das revistas por ano"), plotOutput("grafico")),
      card(card_header("Todas as revistas da área"), tableOutput("historico"))
    )
  )
)

ui <- page_fluid(theme = tema, uiOutput("tela"))


# Servidor #

server <- function(input, output, session) {

  # Cada pessoa que abre o app tem a sua conexão com o banco
  con <- dbConnect(SQLite(), "dados/simulador.sqlite")

  # Tabelas temporárias (somem quando a pessoa fecha o app)
  dbExecute(con, "CREATE TEMP TABLE afastamentos (inicio TEXT, fim TEXT)")
  dbExecute(con, "CREATE TEMP TABLE dias_afastado (dia TEXT)")
  dbExecute(con, "CREATE TEMP TABLE notas (ano INTEGER, titulo TEXT, revista TEXT, issn TEXT, nota REAL, situacao TEXT)")
  dbExecute(con, "CREATE TEMP TABLE simulados (revista TEXT, nota REAL)")

  # Quando a pessoa fecha o app: fecha o banco e apaga o currículo
  session$onSessionEnded(function() {
    dbDisconnect(con)
    unlink(isolate(input$lattes$datapath))
  })

  guardado <- reactiveValues(total = 0) # resultados para o relatório em PDF


  # Login
  logado <- reactiveVal(FALSE)

  output$tela <- renderUI({
    if (logado()) {
      tela_simulador
    } else {
      tela_login
    }
  })

  observeEvent(input$entrar, {
    if (senha_certa != "" && input$senha == senha_certa) {
      logado(TRUE)
    } else {
      Sys.sleep(1) # espera 1 segundo para atrapalhar quem tenta adivinhar
      output$erro <- renderText("Senha errada.")
    }
  })


  # Afastamentos
  mostrar_afastamentos <- function() {
    tabela <- dbGetQuery(con, "
      SELECT STRFTIME('%d/%m/%Y', inicio) AS inicio, STRFTIME('%d/%m/%Y', fim) AS fim
      FROM afastamentos
    ")
    output$lista_afastamentos <- renderTable(tabela_tela(tabela))
  }

  observeEvent(input$adicionar_afastamento, {
    if (input$afastamento[1] > input$afastamento[2]) {
      showNotification("A data de início é depois da data de fim.")
      return()
    }
    dbExecute(con, "INSERT INTO afastamentos VALUES (?, ?)",
              params = list(as.character(input$afastamento[1]), as.character(input$afastamento[2])))
    mostrar_afastamentos()
  })

  observeEvent(input$limpar_afastamentos, {
    dbExecute(con, "DELETE FROM afastamentos")
    mostrar_afastamentos()
  })


  # Caixas de resultado antes do primeiro cálculo
  output$pontuacao <- renderText("—")
  output$caixa_resultado <- renderUI(
    caixa("Resultado", "Envie o currículo", "circle-question", "light")
  )


  # Botão "Calcular"
  observeEvent(input$calcular, {

    if (is.null(input$lattes)) {
      showNotification("Envie o currículo primeiro.")
      return()
    }

    # 1. Ler o currículo
    artigos <- try(ler_lattes(input$lattes$datapath, input$lattes$name))
    if (inherits(artigos, "try-error")) {
      showNotification("Arquivo inválido. Envie o currículo Lattes em .zip, .xml ou .html.", type = "error")
      return()
    }

    # 2. Afastamentos: cada dia de afastamento vira uma linha na tabela dias_afastado
    dbExecute(con, "DELETE FROM dias_afastado")
    afastamentos <- dbGetQuery(con, "SELECT inicio, fim FROM afastamentos")

    if (nrow(afastamentos) > 0) {
      for (i in 1:nrow(afastamentos)) {
        dias <- seq(as.Date(afastamentos$inicio[i]), as.Date(afastamentos$fim[i]), by = "day")
        dbWriteTable(con, "dias_afastado", data.frame(dia = as.character(dias)), append = TRUE)
      }
    }

    inicio <- input$periodo[1]
    fim <- input$periodo[2]

    # Conta os dias diferentes dentro do período
    dias_afastado <- dbGetQuery(con, "
      SELECT COUNT(DISTINCT dia) AS total
      FROM dias_afastado
      WHERE dia >= ? AND dia <= ?
    ", params = list(as.character(inicio), as.character(fim)))$total

    # O início do período volta o número de dias de afastamento
    novo_inicio <- inicio - dias_afastado
    ano_inicio <- as.numeric(format(novo_inicio, "%Y"))
    ano_fim <- as.numeric(format(fim, "%Y"))

    # 3. Calcular as notas
    calcular_notas(con, artigos, ano_inicio, ano_fim)

    todos <- dbGetQuery(con, "
      SELECT ano, revista, titulo, nota, situacao
      FROM notas
      ORDER BY nota DESC
    ")

    melhores <- dbGetQuery(con, "
      SELECT ano, revista, titulo, nota
      FROM notas
      WHERE situacao = 'Válido'
      ORDER BY nota DESC
      LIMIT 4
    ")

    total <- sum(melhores$nota)

    if (total >= 1.25) {
      resultado <- "Atinge o mínimo"
    } else {
      resultado <- "Não atinge o mínimo"
    }

    # 4. Mostrar na tela
    texto_periodo <- paste0("Contam os artigos de ", ano_inicio, " a ", ano_fim,
                            " (", dias_afastado, " dias de afastamento)")

    output$periodo_texto <- renderText(texto_periodo)
    output$pontuacao <- renderText(virgula(total))
    output$caixa_resultado <- renderUI(
      caixa("Resultado", resultado,
            if (total >= 1.25) "circle-check" else "circle-xmark",
            if (total >= 1.25) "success" else "danger")
    )
    output$melhores <- renderTable(tabela_tela(melhores))
    output$todos <- renderTable(tabela_tela(todos))

    # 5. Guardar para o relatório
    guardado$periodo <- texto_periodo
    guardado$afastamentos <- afastamentos
    guardado$total <- total
    guardado$resultado <- resultado
    guardado$melhores <- melhores
    guardado$todos <- todos
  })


  # Relatório em PDF
  output$baixar <- downloadHandler(
    filename = "relatorio_ppge.pdf",
    content = function(file) {
      rmarkdown::render("relatorio.Rmd", output_file = file, intermediates_dir = tempdir(),
                        envir = new.env(),
                        params = list(nome = input$nome,
                                      periodo = guardado$periodo,
                                      afastamentos = guardado$afastamentos,
                                      total = guardado$total,
                                      resultado = guardado$resultado,
                                      melhores = guardado$melhores,
                                      todos = guardado$todos))
    }
  )


  # Simulação
  output$pontuacao_atual <- renderText(virgula(guardado$total))
  output$simulacao_texto <- renderText("—")

  mostrar_simulacao <- function() {
    tabela <- dbGetQuery(con, "
      SELECT revista, 'Artigo do currículo' AS tipo, nota FROM notas WHERE situacao = 'Válido'
      UNION ALL
      SELECT revista, '<span class=\"destaque\">Artigo simulado</span>' AS tipo, nota FROM simulados WHERE nota >= 0.25
      ORDER BY nota DESC
      LIMIT 4
    ")
    # sanitize.text.function deixa o <span> virar HTML (a linha do artigo simulado fica colorida)
    output$simulacao <- renderTable(tabela_tela(tabela), sanitize.text.function = function(x) x)
    output$simulacao_texto <- renderText(virgula(sum(tabela$nota)))
  }

  observeEvent(input$buscar, {
    texto <- paste0("%", gsub("-", "", input$busca), "%")

    # Se escolheu uma área, só entram as revistas dessa área.
    # As melhores revistas aparecem primeiro, com a nota ao lado do nome.
    achadas <- dbGetQuery(con, "
      SELECT DISTINCT revistas.Sourceid,
             revistas.nome || ' (nota ' || REPLACE(PRINTF('%.3f', revistas.nota), '.', ',') || ')' AS rotulo,
             revistas.nota
      FROM revistas
      LEFT JOIN issn ON issn.Sourceid = revistas.Sourceid
      WHERE (revistas.nome LIKE ? OR issn.issn LIKE ?)
        AND (? = '' OR revistas.Sourceid IN (SELECT Sourceid FROM percentis WHERE area = ?))
      ORDER BY revistas.nota DESC
      LIMIT 50
    ", params = list(texto, texto, input$busca_area, input$busca_area))

    if (nrow(achadas) == 0) {
      showNotification("Nenhuma revista encontrada.")
    }

    updateSelectInput(session, "revista_escolhida", choices = setNames(achadas$Sourceid, achadas$rotulo))
  })

  observeEvent(input$adicionar, {
    dbExecute(con, "
      INSERT INTO simulados
      SELECT nome, nota FROM revistas WHERE Sourceid = ?
    ", params = list(input$revista_escolhida))
    mostrar_simulacao()
  })

  observeEvent(input$limpar, {
    dbExecute(con, "DELETE FROM simulados")
    mostrar_simulacao()
  })


  # Histórico por área
  # Tabela da área: as revistas que estão no gráfico vêm primeiro e destacadas
  output$historico <- renderTable({
    tabela <- dbGetQuery(con, "
      SELECT revistas.nome AS revista, percentis.ano, percentis.percentil
      FROM percentis
      JOIN revistas ON revistas.Sourceid = percentis.Sourceid
      WHERE percentis.area = ?
      ORDER BY revistas.nome, percentis.ano
    ", params = list(input$area))
    no_grafico <- tabela$revista %in% input$revistas_grafico
    tabela$percentil <- virgula(tabela$percentil)
    tabela$revista[no_grafico] <- paste0('<span class="destaque">', tabela$revista[no_grafico], '</span>')
    tabela_tela(rbind(tabela[no_grafico, ], tabela[!no_grafico, ]))
  }, sanitize.text.function = function(x) x)

  observeEvent(input$area, {
    # Lista de revistas da área, das melhores para as piores
    # (pelo percentil dentro desta área).
    # As 3 primeiras já aparecem no gráfico.
    nomes <- dbGetQuery(con, "
      SELECT revistas.nome
      FROM percentis
      JOIN revistas ON revistas.Sourceid = percentis.Sourceid
      WHERE percentis.area = ?
      GROUP BY revistas.nome
      ORDER BY MAX(percentis.percentil) DESC
    ", params = list(input$area))$nome
    updateSelectInput(session, "revistas_grafico", choices = nomes, selected = head(nomes, 3))
  })

  output$grafico <- renderPlot({
    dados <- dbGetQuery(con, "
      SELECT revistas.nome AS revista, percentis.ano, percentis.percentil
      FROM percentis
      JOIN revistas ON revistas.Sourceid = percentis.Sourceid
      WHERE percentis.area = ?
    ", params = list(input$area))

    # Fica só com as revistas escolhidas
    dados <- dados[dados$revista %in% input$revistas_grafico, ]

    ggplot(dados, aes(x = ano, y = percentil, colour = revista)) +
      geom_hline(yintercept = 0.25, linetype = "dashed", colour = "grey60") +
      geom_line(linewidth = 1.2) +
      geom_point(size = 3) +
      scale_y_continuous(limits = c(0, 1), labels = virgula) +
      labs(x = "Ano", y = "Percentil", colour = NULL) +
      scale_colour_manual(values = rep(c(vermelho, preto, "#8C8C8C", "#F28C8F", "#4D4D4D"), 10)) +
      theme_minimal(base_size = 15) +
      theme(legend.position = "bottom", legend.direction = "vertical")
  })
}

shinyApp(ui, server)
