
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
anos_scimago <- dbGetQuery(con, "SELECT DISTINCT ano FROM percentis ORDER BY ano")$ano

# Período de avaliação: do primeiro ao último ano do SCImago que está no banco.
# Quando entrar um ano novo no criar_banco.R, o período muda sozinho.
inicio_periodo <- as.Date(paste0(min(anos_scimago), "-01-01"))
fim_periodo <- as.Date(paste0(max(anos_scimago), "-12-31"))
texto_periodo_fixo <- paste(format(inicio_periodo, "%d/%m/%Y"), "a", format(fim_periodo, "%d/%m/%Y"))
texto_anos <- paste(min(anos_scimago), "e", max(anos_scimago))   # ex.: "2022 e 2025"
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
  tr:has(.nao-pontua) > td { color: #8C8C8C; }
  .cartao-aba {
    display: flex; flex-direction: column; width: 100%; height: 100%;
    text-align: left; white-space: normal; padding: 1.25rem;
    background: var(--bs-body-bg); color: var(--bs-body-color);
    border: 1px solid var(--bs-border-color); border-radius: 0.6rem;
    transition: border-color 0.2s, box-shadow 0.2s, transform 0.2s;
  }
  .cartao-aba:hover, .cartao-aba:focus-visible {
    border-color: #D7191F; color: var(--bs-body-color);
    background: var(--bs-body-bg); box-shadow: 0 4px 14px rgba(0,0,0,0.10);
    transform: translateY(-3px);
  }
  .cartao-aba .cartao-link { color: #D7191F; margin-top: auto; align-self: flex-end; }
  .cartao-pdf { border-left: 5px solid #D7191F; }
  .caixa-senha { background: #FCE4E4; border: 2px solid #D7191F; border-radius: 0.6rem; padding: 1rem; }
  .accordion-button { font-weight: 600; }
  .accordion-button:not(.collapsed) { color: #D7191F; background: #FCE4E4; }
  .accordion-body { border-left: 4px solid #D7191F; background: #FAFAFA; }
  #baixar:hover, #baixar:active { background: white !important; color: #1D1D1B !important; border-color: #1D1D1B !important; }
  .passo-numero { display: inline-flex; align-items: center; justify-content: center;
                  width: 2rem; height: 2rem; border-radius: 50%;
                  background: #D7191F; color: white; font-weight: 600; margin-right: 0.5rem; }
")

# Ícone "?" que mostra uma explicação ao passar o mouse
ajuda <- function(texto) {
  tooltip(icon("circle-question", class = "text-muted"), texto)
}

# Cartão de um passo numerado (aba Início e aba Como baixar)
passo <- function(numero, titulo, ...) {
  card(card_body(h5(span(numero, class = "passo-numero"), titulo), ...))
}

# Caixa de número (pontuação, mínimo, resultado): baixinha, com o ícone pequeno no título
caixa <- function(titulo, valor, icone, cor) {
  value_box(span(icon(icone), " ", titulo), valor, theme = cor)
}

# Logos: ficam na pasta "logos"; o addResourcePath deixa o app usar essa pasta
addResourcePath("logos", "logos")

# Prints do guia "Como baixar"; ficam na pasta "imagens"
addResourcePath("imagens", "imagens")

# Link "Ver imagem" que abre o print embaixo do passo (fica fechado até clicar)
ver_imagem <- function(arquivo) {
  endereco <- paste0("imagens/", arquivo)
  tags$details(class = "mt-2",
    tags$summary(icon("image"), " Ver imagem", class = "text-unicamp", style = "cursor: pointer;"),
    a(href = endereco, target = "_blank",
      img(src = endereco, class = "img-fluid border rounded mt-2")),
    p("Clique na imagem para ampliar.", class = "small text-muted mb-0"))
}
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
      # Passo 1: e-mail institucional. O campo da senha só aparece se o e-mail for aceito.
      textInput("email", "E-mail institucional", placeholder = "nome@unicamp.br", width = "100%"),
      actionButton("continuar", "Continuar", class = "btn-primary w-100"),
      div(textOutput("erro_email"), class = "text-danger"),
      uiOutput("campo_senha")
    )
  ),
  # Faz o Enter apertar o botão (no e-mail: Continuar; na senha: Entrar)
  tags$script(HTML("
    $(document).on('keyup', '#email', function(e) { if (e.key === 'Enter') $('#continuar').click(); });
    $(document).on('keyup', '#senha', function(e) { if (e.key === 'Enter') $('#entrar').click(); });
  "))
)

# Cartão com uma regra da aba Início
regra <- function(icone, titulo, texto) {
  card(card_body(h5(icon(icone, class = "text-unicamp"), " ", titulo), p(texto)))
}

# Cartão clicável que leva a outra aba (o botão chama "ir_" + id)
cartao_aba <- function(id, icone, titulo, texto) {
  actionButton(
    inputId = paste0("ir_", id),
    label = tagList(
      span(icon(icone, class = "text-unicamp"), " ", titulo,
           class = "h5 d-block mb-2"),
      span(texto, class = "d-block mb-3"),
      span("Acessar aba ", icon("arrow-right"),
           class = "cartao-link small fw-semibold")
    ),
    class = "cartao-aba"
  )
}

# Passo numerado que também é botão: leva para a aba Calcular
passo_link <- function(id, numero, titulo, texto) {
  actionButton(id, class = "cartao-aba", label = tagList(
    span(span(numero, class = "passo-numero"), titulo, class = "h5 d-block mb-2"),
    span(texto, class = "d-block mb-3"),
    span("Ir para a aba Calcular ", icon("arrow-right"), class = "cartao-link small fw-semibold")
  ))
}

tela_simulador <- navset_bar(
  id = "abas",
  title = actionLink("ir_inicio", span(logos(36), span(nome_app, class = "ms-3 fw-semibold")),
                     style = "color: inherit; text-decoration: none;"),
  navbar_options = navbar_options(bg = "white", theme = "light"),

  # Aba Início: o que é, passo a passo, o que tem em cada aba, regras e dúvidas
  nav_panel("Início", icon = icon("house"),
    div(class = "my-4",
      h2(nome_app),
      p("Descubra se a sua produção científica atinge o mínimo para o credenciamento docente no PPGE.",
        class = "lead text-muted"),
      actionButton("comecar", "Começar simulação", icon = icon("arrow-right"), class = "btn-primary btn-lg")
    ),

    h4("Como funciona"),
    layout_column_wrap(
      width = 1/3,
      passo(1, "Baixe seu currículo",
            p("No Lattes, em HTML ou XML."),
            actionLink("ir_guia", "Veja como baixar")),
      passo(2, "Preencha os dados",
            p("Na aba Calcular: licenças (se houver) e o arquivo do currículo.")),
      passo(3, "Veja o resultado",
            p("A pontuação, os 4 melhores artigos e o relatório em PDF para baixar."))
    ),

    h4("O que tem em cada aba", class = "mt-4"),
    layout_column_wrap(
      width = 1/4,
      cartao_aba("calcular", "calculator", "Calcular", "Sua pontuação a partir do currículo Lattes."),
      cartao_aba("simulacao", "flask", "Simulação", "E se eu publicar na revista X? Veja como a pontuação mudaria."),
      cartao_aba("explorar", "chart-line", "Explorar revistas", "O ranking das revistas de uma área e como elas evoluíram ano a ano."),
      cartao_aba("baixar", "download", "Como baixar", "Passo a passo para baixar o currículo em XML ou HTML.")
    ),

    h4("Regras", class = "mt-4"),
    layout_column_wrap(
      width = 1/4,
      regra("star", "Nota do artigo",
            paste0("É o maior percentil da revista entre ", texto_anos, ", segundo o SCImago.")),
      regra("calendar", "Período",
            paste0("São 4 anos (", texto_anos, "). Licença médica faz o início voltar os dias da licença; ",
                   "cada licença parental e o caso PcD somam 2 anos. Tudo soma.")),
      regra("ban", "Não pontuam",
            "Nota abaixo de 0,25, revista fora do SCImago e artigo sem ISSN."),
      regra("trophy", "Mínimo",
            "A soma dos 4 melhores artigos precisa ser 1,25 ou mais.")
    ),

    h4("Dúvidas frequentes", class = "mt-4"),
    accordion(
      open = FALSE,
      accordion_panel("O que é percentil?",
        "É a posição da revista entre as revistas da mesma área no SCImago. Percentil 0,90 quer dizer ",
        "que a revista tem SJR maior ou igual ao de 90% das revistas da área. Quanto mais perto de 1, melhor."),
      accordion_panel("Por que meu artigo não pontuou?",
        "A aba Calcular mostra o motivo na coluna Situação: nota abaixo de 0,25, revista que não está ",
        "no SCImago ou artigo sem ISSN no currículo. Artigos fora do período de avaliação não aparecem."),
      accordion_panel("Como as licenças funcionam?",
        "Elas aumentam o período de avaliação e somam entre si. Licença médica: o início do período volta ",
        "o número de dias da licença (um dia que está em duas licenças conta uma vez). Licença parental: ",
        "cada uma soma 2 anos. Docente PcD, ou com cônjuge ou dependente com deficiência ou que precisa de ",
        "cuidados especiais contínuos: soma 2 anos. A nota das revistas continua sendo o maior percentil entre ",
        texto_anos, "."),
      accordion_panel("XML ou HTML: qual usar?",
        "Os dois funcionam. O XML traz o ISSN de todos os artigos. No HTML, o ISSN só aparece para revistas ",
        "com JCR, e artigos em revistas sem JCR ficam sem nota."),
      accordion_panel("Meus dados ficam salvos?",
        "Não. O currículo é usado só para o cálculo e é apagado quando você fecha o simulador. ",
        "O relatório em PDF é gerado só no momento do download.")
    ),
    br()
  ),

  nav_panel("Calcular", icon = icon("calculator"),
    layout_sidebar(
      sidebar = sidebar(
        width = 340,
        h6(span(1, class = "passo-numero"), "Seus dados"),
        textInput("nome", "Seu nome"),
        p(strong("Período de avaliação: "), texto_periodo_fixo, " ",
          ajuda("Definido pelos anos do SCImago que estão no simulador.")),
        h6(span(2, class = "passo-numero"), "Licenças (se houver)",
           ajuda("As licenças aumentam o período de avaliação, e entram artigos de anos anteriores. Elas somam entre si.")),
        p(strong("Licença médica"), class = "mb-0"),
        p("Escolha as datas e clique em Adicionar. O início do período volta o número de dias da licença.",
          class = "small text-muted mb-1"),
        dateRangeInput("afastamento", NULL, format = "dd/mm/yyyy", separator = "até", language = "pt-BR"),
        div(class = "d-flex gap-2",
            actionButton("adicionar_afastamento", "Adicionar", icon = icon("plus"), class = "btn-sm"),
            actionButton("limpar_afastamentos", "Limpar", class = "btn-sm")),
        uiOutput("lista_afastamentos"),
        numericInput("parentais", "Licenças parentais (cada uma soma 2 anos)", value = 0, min = 0, max = 3, step = 1),
        checkboxInput("pcd", "Sou docente PcD, ou tenho cônjuge ou dependente com deficiência ou que precisa de cuidados especiais contínuos (soma 2 anos)"),
        h6(span(3, class = "passo-numero"), "Currículo"),
        fileInput("lattes", "Currículo Lattes (.zip, .xml ou .html)", accept = c(".zip", ".xml", ".html", ".htm"),
                  buttonLabel = "Escolher", placeholder = "Nenhum arquivo"),
        tags$small(
          actionLink("ir_guia2", "Como baixar o currículo (XML ou HTML)"),
          p(class = "text-muted mt-1",
            "No HTML, o ISSN só aparece para revistas com JCR; artigos em revistas sem JCR ficam sem nota. ",
            "Para o cálculo completo, prefira o XML.")
        ),
        h6(span(4, class = "passo-numero"), "Calcular", class = "mt-2"),
        actionButton("calcular", "Calcular", icon = icon("play"), class = "btn-primary")
      ),
      # Antes do cálculo aparece um aviso; depois, o resultado (montado no servidor)
      uiOutput("area_resultado")
    )
  ),

  nav_panel("Simulação", icon = icon("flask"),
    layout_sidebar(
      sidebar = sidebar(
        width = 340,
        p("Procure uma revista e veja como um artigo novo nela mudaria a sua pontuação."),
        textInput("busca", "Nome ou ISSN da revista"),
        selectInput("busca_area", "Área", choices = c("Todas as áreas" = "", lista_areas)),
        actionButton("buscar", "Buscar", icon = icon("magnifying-glass")),
        selectInput("revista_escolhida", "Revista", choices = NULL, width = "100%"),
        actionButton("adicionar", "Adicionar artigo", icon = icon("plus"), class = "btn-primary"),
        div(class = "d-flex gap-2",
            actionButton("desfazer", "Desfazer último", icon = icon("rotate-left"), class = "btn-sm"),
            actionButton("limpar", "Limpar tudo", class = "btn-sm"))
      ),
      uiOutput("aviso_simulacao"),
      layout_column_wrap(
        width = 1/2, fill = FALSE,
        caixa("Pontuação atual", textOutput("pontuacao_atual"), "star", "light"),
        uiOutput("caixa_simulacao")
      ),
      div(textOutput("falta_simulacao"), class = "fw-semibold mb-3"),
      card(card_header("Os 4 melhores artigos com a simulação"), tableOutput("simulacao")),
      card(card_header("Artigos simulados que você adicionou"), uiOutput("lista_simulados"))
    )
  ),

  nav_panel("Explorar revistas", icon = icon("chart-line"),
    layout_sidebar(
      sidebar = sidebar(
        width = 340,
        p("Veja quais são as melhores revistas de uma área e como elas evoluíram de ano a ano."),
        h6(span(1, class = "passo-numero"), "Escolha a área"),
        selectInput("area", NULL, choices = lista_areas),
        h6(span(2, class = "passo-numero"), "Escolha as revistas para comparar"),
        p("As 3 melhores da área já vêm marcadas. Digite o nome para procurar outra; ",
          "clique no x ao lado do nome para tirar.", class = "small text-muted mb-1"),
        selectizeInput("revistas_grafico", NULL, choices = NULL, multiple = TRUE,
                       options = list(plugins = list("remove_button")))
      ),
      div(class = "alert alert-light border",
          icon("circle-info"), strong(" Como ler: "),
          "o percentil é a posição da revista entre as revistas da mesma área (1 é a melhor). ",
          "A nota no simulador é o maior percentil da revista. Abaixo de 0,25 (linha tracejada), o artigo não pontua."),
      card(card_header("Percentil das revistas escolhidas, ano a ano"), plotOutput("grafico")),
      card(card_header(textOutput("titulo_ranking", inline = TRUE)), tableOutput("historico"),
           p("Em destaque, as revistas que estão no gráfico.", class = "small text-muted px-3"))
    )
  ),

  # Aba Como baixar: Opção 1 em HTML e Opção 2 em XML (baseado no guia da UFJF)
  nav_panel("Como baixar", icon = icon("download"),
    div(class = "my-4",
      h2("Como baixar o currículo"),
      p("O simulador aceita o currículo Lattes em HTML ou em XML. O XML traz o ISSN de todos os artigos; ",
        "o HTML, só das revistas com JCR.", class = "lead text-muted")
    ),

    h4(icon("globe", class = "text-unicamp"), " Opção 1: em HTML"),
    p("A página pública do currículo, salva pelo navegador. Não precisa de login.", class = "text-muted"),
    layout_column_wrap(
      width = 1/3,
      passo(1, "Abra a busca de currículos",
            p(HTML('Entre em <a href="https://busca-cv-lattes.cnpq.br/busca" target="_blank">busca-cv-lattes.cnpq.br/busca</a>.'))),
      passo(2, "Encontre o docente",
            p(HTML("Digite o <strong>nome</strong> na busca e clique no nome do docente na lista de resultados."))),
      passo(3, "Abra todas as seções",
            p(HTML("Com o currículo aberto, clique em <strong>Expandir todas as seções</strong>, no alto da página, e espere carregar.")),
            ver_imagem("expandir_secoes.png")),
      passo(4, "Salve a página",
            p(HTML("Aperte <strong>Ctrl + S</strong> no teclado (no Mac, <strong>Cmd + S</strong>)."))),
      passo(5, "Escolha o tipo certo",
            p(HTML("Em <strong>Tipo</strong>, escolha <strong>Página da Web, completa</strong> ",
                   "(dependendo do navegador, aparece como \"Página Web, Completa\" ou \"Página da Web, concluída\") e salve. ",
                   "Não use \"somente HTML\" nem \"arquivo único\": o simulador não consegue ler esses arquivos.")),
            ver_imagem("salvar_pagina.png")),
      passo_link("ir_calcular_html", 6, "Envie no simulador",
                 HTML("Na aba <strong>Calcular</strong>, escolha o arquivo <strong>.html</strong> no passo 3 (Currículo). ",
                      "A pasta que é salva junto não precisa ser enviada."))
    ),
    div(class = "alert alert-warning mt-3",
        icon("circle-info"), " No HTML, o ISSN só aparece para revistas com JCR. ",
        "Artigos em revistas sem JCR ficam sem nota. Para o cálculo completo, use o XML."),

    h4(icon("file-code", class = "text-unicamp"), " Opção 2: em XML", class = "mt-4"),
    p("Só o próprio docente consegue baixar, entrando com o seu login.", class = "text-muted"),
    layout_column_wrap(
      width = 1/3,
      passo(1, "Acesse o Lattes",
            p(HTML('Entre em <a href="https://lattes.cnpq.br/" target="_blank">lattes.cnpq.br</a> e clique em <strong>Atualizar currículo</strong>.'))),
      passo(2, "Faça login",
            p(HTML("Entre com o seu <strong>CPF e senha</strong> ou pelo <strong>gov.br</strong>."))),
      passo(3, "Exporte o currículo",
            p(HTML("Na barra lateral, à esquerda, clique no ícone <strong>Exportar currículo</strong>."))),
      passo(4, "Escolha XML",
            p(HTML("Marque a opção <strong>XML</strong> e clique em <strong>Confirmar</strong>."))),
      passo(5, "Guarde o arquivo",
            p(HTML("O download de um arquivo <strong>.zip</strong> começa sozinho. Não precisa descompactar."))),
      passo_link("ir_calcular_xml", 6, "Envie no simulador",
                 HTML("Na aba <strong>Calcular</strong>, escolha o arquivo .zip no passo 3 (Currículo)."))
    ),
    p(class = "small text-muted mt-2", "Fonte: ",
      a("guia da Pró-Reitoria de Pós-Graduação e Pesquisa da UFJF", target = "_blank",
        href = "https://www2.ufjf.br/propp/2024/11/13/como-gerar-o-arquivo-xml-do-curriculo-lattes/")),
    br()
  )
)

# Aviso do PDF: ao clicar, desativa o botão e mostra "Gerando..."; quando o servidor avisa, volta ao normal
aviso_pdf <- tags$script(HTML("
  $(document).on('click', '#baixar', function() {
    $('#baixar').addClass('disabled');
    $('#aviso_pdf').html('<span class=\"spinner-border spinner-border-sm\"></span> Gerando o relatório... aguarde, o download começa sozinho.');
  });
  Shiny.addCustomMessageHandler('pdf_pronto', function(x) {
    $('#baixar').removeClass('disabled');
    $('#aviso_pdf').text('Relatório pronto! Veja na pasta de downloads.');
  });
"))

ui <- page_fluid(theme = tema, aviso_pdf, uiOutput("tela"))


# Servidor #

server <- function(input, output, session) {

  # Cada pessoa que abre o app tem a sua conexão com o banco
  con <- dbConnect(SQLite(), "dados/simulador.sqlite")

  # Tabelas temporárias (somem quando a pessoa fecha o app)
  dbExecute(con, "CREATE TEMP TABLE afastamentos (inicio TEXT, fim TEXT)")
  dbExecute(con, "CREATE TEMP TABLE dias_afastado (dia TEXT)")
  dbExecute(con, "CREATE TEMP TABLE notas (ano INTEGER, titulo TEXT, revista TEXT, issn TEXT, nota REAL, situacao TEXT)")
  dbExecute(con, "CREATE TEMP TABLE simulados (revista TEXT, nota REAL)")

  # Finais de e-mail aceitos no login (e-mail institucional da Unicamp)
  dbExecute(con, "CREATE TEMP TABLE finais_email (final TEXT)")
  dbExecute(con, "INSERT INTO finais_email VALUES ('@unicamp.br'), ('@dac.unicamp.br'), ('@ime.unicamp.br')")

  # Quando a pessoa fecha o app: fecha o banco e apaga o currículo
  session$onSessionEnded(function() {
    dbDisconnect(con)
    unlink(isolate(input$lattes$datapath))
  })

  guardado <- reactiveValues(total = 0) # resultados para o relatório em PDF
  calculado <- reactiveVal(FALSE)       # vira TRUE depois do primeiro cálculo

  # Botões que levam para outras abas
  observeEvent(input$comecar, nav_select("abas", "Calcular"))
  observeEvent(input$ir_guia, nav_select("abas", "Como baixar"))
  observeEvent(input$ir_guia2, nav_select("abas", "Como baixar"))
  observeEvent(input$ir_inicio, nav_select("abas", "Início"))
  observeEvent(input$ir_calcular, nav_select("abas", "Calcular"))
  observeEvent(input$ir_simulacao, nav_select("abas", "Simulação"))
  observeEvent(input$ir_explorar, nav_select("abas", "Explorar revistas"))
  observeEvent(input$ir_baixar, nav_select("abas", "Como baixar"))
  observeEvent(input$ir_calcular_html, nav_select("abas", "Calcular"))
  observeEvent(input$ir_calcular_xml, nav_select("abas", "Calcular"))

  # Frase de quanto falta para o mínimo (1,25)
  falta <- function(total) {
    if (total >= 1.25) {
      "A pontuação atinge o mínimo de 1,250."
    } else {
      paste0("Faltam ", virgula(1.25 - total), " pontos para atingir o mínimo de 1,250.")
    }
  }


  # Login
  logado <- reactiveVal(FALSE)

  output$tela <- renderUI({
    if (logado()) {
      tela_simulador
    } else {
      tela_login
    }
  })

  # Passo 1: o e-mail termina com algum final da tabela?
  # '%' || final vira '%@unicamp.br', ou seja, "termina com @unicamp.br"
  observeEvent(input$continuar, {
    achou <- dbGetQuery(con, "SELECT COUNT(*) AS n FROM finais_email WHERE TRIM(?) LIKE '%' || final",
                        params = list(input$email))$n
    if (achou > 0) {
      output$erro_email <- renderText("")
      output$campo_senha <- renderUI(div(
        class = "caixa-senha mt-3",
        p("A senha do simulador é: ", strong(senha_certa)),
        passwordInput("senha", "Digite a senha para entrar", width = "100%"),
        actionButton("entrar", "Entrar", class = "btn-primary w-100"),
        div(textOutput("erro"), class = "text-danger"),
        # Desce a tela até a senha e já deixa o cursor nela (ajuda em telas pequenas)
        tags$script("setTimeout(function() { var s = document.getElementById('senha');
                     s.scrollIntoView({behavior: 'smooth', block: 'center'}); s.focus(); }, 300);")
      ))
    } else {
      output$campo_senha <- renderUI(NULL)
      output$erro_email <- renderText("Use o seu e-mail institucional da Unicamp (ex.: nome@unicamp.br).")
    }
  })

  # Passo 2: a senha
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
      SELECT STRFTIME('%d/%m/%Y', inicio) || ' a ' || STRFTIME('%d/%m/%Y', fim) AS periodo
      FROM afastamentos
    ")
    output$lista_afastamentos <- renderUI({
      if (nrow(tabela) == 0) {
        p("Nenhum afastamento adicionado.", class = "small text-muted")
      } else {
        tags$ul(class = "small", lapply(tabela$periodo, tags$li))
      }
    })
  }
  mostrar_afastamentos()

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


  # Lado direito da aba Calcular: aviso antes do cálculo, resultado depois
  output$area_resultado <- renderUI({
    if (!calculado()) {
      card(card_body(class = "text-center py-5 text-muted",
        h1(icon("file-import")),
        h5("Preencha os dados à esquerda e clique em Calcular"),
        p("Seu resultado aparece aqui.")))
    } else {
      tagList(
        layout_column_wrap(
          width = 1/3, fill = FALSE,
          caixa("Pontuação", textOutput("pontuacao"), "star", "primary"),
          caixa("Mínimo", "1,250", "flag-checkered", "light"),
          uiOutput("caixa_resultado")
        ),
        div(textOutput("falta_texto"), class = "fw-semibold"),
        div(textOutput("periodo_texto"), class = "text-muted mb-3"),
        # Relatório em PDF: logo depois do resultado, num cartão destacado
        card(class = "cartao-pdf", card_body(
          div(class = "d-flex flex-wrap align-items-center gap-3",
            div(class = "flex-grow-1",
              h5(icon("file-pdf", class = "text-unicamp"), " Relatório em PDF", class = "mb-1"),
              p("O resultado, os artigos e as regras num arquivo para guardar ou enviar.", class = "mb-0 text-muted")),
            downloadButton("baixar", "Baixar relatório", class = "btn-primary")),
          div(id = "aviso_pdf", class = "small text-muted mt-2")
        )),
        card(card_header("Os 4 melhores artigos"), tableOutput("melhores")),
        card(card_header("Todos os artigos do período"), tableOutput("todos"),
             p("Em cinza, os artigos que não entram na pontuação.", class = "small text-muted px-3"))
      )
    }
  })


  # Botão "Calcular"
  observeEvent(input$calcular, {

    if (is.null(input$lattes)) {
      showNotification("Envie o currículo primeiro (passo 3).")
      return()
    }

    # Mostra "Calculando..." enquanto as contas rodam
    withProgress(message = "Calculando...", {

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

    inicio <- inicio_periodo
    fim <- fim_periodo

    # Conta os dias diferentes dentro do período
    dias_afastado <- dbGetQuery(con, "
      SELECT COUNT(DISTINCT dia) AS total
      FROM dias_afastado
      WHERE dia >= ? AND dia <= ?
    ", params = list(as.character(inicio), as.character(fim)))$total

    # Licença médica: o início do período volta os dias da licença
    novo_inicio <- inicio - dias_afastado

    # Licença parental (cada uma) e PcD: somam 2 anos cada
    parentais <- if (is.na(input$parentais)) 0 else input$parentais
    anos_a_mais <- 2 * parentais + if (input$pcd) 2 else 0

    ano_inicio <- as.numeric(format(novo_inicio, "%Y")) - anos_a_mais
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
                            " (", dias_afastado, " dias de licença médica, ",
                            parentais, if (parentais == 1) " licença parental" else " licenças parentais",
                            if (input$pcd) ", ampliação PcD" else "", ")")

    output$periodo_texto <- renderText(texto_periodo)
    output$falta_texto <- renderText(falta(total))
    output$pontuacao <- renderText(virgula(total))
    output$caixa_resultado <- renderUI(
      caixa("Resultado", resultado,
            if (total >= 1.25) "circle-check" else "circle-xmark",
            if (total >= 1.25) "success" else "danger")
    )
    output$melhores <- renderTable(tabela_tela(melhores))

    # Artigos que não pontuam ficam em cinza (o <span> vira HTML na tabela)
    todos_tela <- todos
    nao <- todos_tela$situacao != "Válido"
    todos_tela$situacao[nao] <- paste0('<span class="nao-pontua">', todos_tela$situacao[nao], '</span>')
    output$todos <- renderTable(tabela_tela(todos_tela), sanitize.text.function = function(x) x)

    # 5. Guardar para o relatório
    guardado$periodo <- texto_periodo
    guardado$afastamentos <- afastamentos
    guardado$total <- total
    guardado$resultado <- resultado
    guardado$melhores <- melhores
    guardado$todos <- todos
    calculado(TRUE)
    mostrar_simulacao()
    })
  })


  # Relatório em PDF
  output$baixar <- downloadHandler(
    filename = "relatorio_ppge.pdf",
    content = function(file) {
      # Quando terminar (mesmo se der erro), avisa o navegador para liberar o botão
      on.exit(session$sendCustomMessage("pdf_pronto", TRUE))
      rmarkdown::render("relatorio.Rmd", output_file = file, intermediates_dir = tempdir(),
                        envir = new.env(),
                        params = list(nome = input$nome,
                                      periodo = guardado$periodo,
                                      afastamentos = guardado$afastamentos,
                                      total = guardado$total,
                                      resultado = guardado$resultado,
                                      melhores = guardado$melhores,
                                      todos = guardado$todos,
                                      anos = texto_anos))
    }
  )


  # Simulação
  output$pontuacao_atual <- renderText(virgula(guardado$total))

  # Aviso quando ainda não há currículo calculado
  output$aviso_simulacao <- renderUI({
    if (!calculado()) {
      div(class = "alert alert-warning",
          icon("circle-info"), " Você ainda não calculou sua pontuação na aba Calcular. ",
          "A simulação vai considerar só os artigos simulados.")
    }
  })

  mostrar_simulacao <- function() {
    # Lista dos artigos simulados que a pessoa adicionou
    simulados <- dbGetQuery(con, "
      SELECT revista || ' (nota ' || REPLACE(PRINTF('%.3f', nota), '.', ',') || ')' AS rotulo
      FROM simulados
      ORDER BY rowid
    ")
    output$lista_simulados <- renderUI({
      if (nrow(simulados) == 0) {
        p("Nenhum artigo simulado ainda.", class = "text-muted px-3")
      } else {
        tags$ol(lapply(simulados$rotulo, tags$li))
      }
    })

    tabela <- dbGetQuery(con, "
      SELECT revista, 'Artigo do currículo' AS tipo, nota FROM notas WHERE situacao = 'Válido'
      UNION ALL
      SELECT revista, '<span class=\"destaque\">Artigo simulado</span>' AS tipo, nota FROM simulados WHERE nota >= 0.25
      ORDER BY nota DESC
      LIMIT 4
    ")
    # sanitize.text.function deixa o <span> virar HTML (a linha do artigo simulado fica colorida)
    output$simulacao <- renderTable(tabela_tela(tabela), sanitize.text.function = function(x) x)
    # Caixa "Com a simulação": verde se atinge o mínimo, vermelha se não
    total_simulado <- sum(tabela$nota)
    output$caixa_simulacao <- renderUI(
      caixa("Com a simulação", virgula(total_simulado), "flask",
            if (total_simulado >= 1.25) "success" else "danger"))
    output$falta_simulacao <- renderText(falta(sum(tabela$nota)))
  }
  mostrar_simulacao()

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

  # Tira só o último artigo simulado adicionado
  observeEvent(input$desfazer, {
    dbExecute(con, "DELETE FROM simulados WHERE rowid = (SELECT MAX(rowid) FROM simulados)")
    mostrar_simulacao()
  })


  # Explorar revistas
  # Ranking da área: uma linha por revista, uma coluna por ano e o maior percentil.
  # As colunas dos anos são montadas a partir dos anos que existem no banco
  # (assim, quando entrar 2026, a coluna aparece sozinha).
  ranking_area <- reactive({
    colunas_anos <- paste0("MAX(CASE WHEN percentis.ano = ", anos_scimago,
                           " THEN percentis.percentil END) AS '", anos_scimago, "'",
                           collapse = ",\n")
    dbGetQuery(con, paste0("
      SELECT revistas.nome AS Revista, ", colunas_anos, ",
             MAX(percentis.percentil) AS 'Melhor percentil'
      FROM percentis
      JOIN revistas ON revistas.Sourceid = percentis.Sourceid
      WHERE percentis.area = ?
      GROUP BY revistas.Sourceid
      ORDER BY MAX(percentis.percentil) DESC
    "), params = list(input$area))
  })

  output$titulo_ranking <- renderText({
    paste0("Ranking da área: as 30 melhores de ", nrow(ranking_area()), " revistas")
  })

  # Mostra as 30 melhores e também as que estão no gráfico (em destaque)
  output$historico <- renderTable({
    tabela <- ranking_area()
    tabela <- cbind(Posição = seq_len(nrow(tabela)), tabela)
    no_grafico <- tabela$Revista %in% input$revistas_grafico
    tabela <- tabela[tabela$Posição <= 30 | no_grafico, ]
    no_grafico <- tabela$Revista %in% input$revistas_grafico
    for (coluna in names(tabela)[-(1:2)]) tabela[[coluna]] <- virgula(tabela[[coluna]])
    tabela$Revista[no_grafico] <- paste0('<span class="destaque">', tabela$Revista[no_grafico], '</span>')
    tabela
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
    updateSelectizeInput(session, "revistas_grafico", choices = nomes, selected = head(nomes, 3))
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
