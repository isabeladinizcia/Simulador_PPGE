
# 3ª ETAPA: PUBLICAR NO SHINYAPPS.IO #

# Na primeira vez, copie do site (Account > Tokens) o comando
# rsconnect::setAccountInfo(...) e rode no CONSOLE.
# Não cole esse comando aqui, porque ele tem a sua chave secreta.

library(rsconnect)

deployApp(
  appFiles = c("app.R", "funcoes.R", "relatorio.Rmd", "dados/simulador.sqlite", ".Renviron",
               "logos/logo_unicamp.png", "logos/logo_imecc.png",
               "imagens/buscar_curriculo.png", "imagens/expandir_secoes.png", "imagens/salvar_pagina.png"),
  appName = "simulador-ppge"
)
