###############################################################################
#
#   Varredura de tempo E1  —  AGD-PSO, revisao Evolutionary Intelligence
#
#   COMO RODAR NO RSTUDIO
#     1. Abra este arquivo no RStudio.
#     2. Clique em "Source" (ou Ctrl+Shift+S).
#     3. Acompanhe o progresso no console. Ele imprime o ETA desde o inicio.
#
#   ANTES DE RODAR, porque o que se mede aqui e tempo:
#     - feche navegador, Teams, OneDrive e atualizacoes;
#     - ponha o plano de energia do Windows em "Alto desempenho"
#       (no "Equilibrado" o Windows reduz o clock e os tempos nao valem);
#     - rode UMA varredura por sessao: termine a E1, confira, so entao a E2.
#
#   Ao final, confira se apareceu o aviso de drift acima de 10%. Se apareceu,
#   algo disputou a CPU: descubra o que era e refaca esta varredura.
#
###############################################################################

# --- localiza a pasta do projeto -------------------------------------------
.aqui <- tryCatch(dirname(normalizePath(sys.frame(1)$ofile)), error = function(e) NULL)
if(is.null(.aqui) && requireNamespace("rstudioapi", quietly = TRUE))
  .aqui <- tryCatch(dirname(rstudioapi::getSourceEditorContext()$path),
                    error = function(e) NULL)
if(is.null(.aqui) || !file.exists(file.path(.aqui, "config.R")))
  stop("Nao encontrei o config.R. No RStudio use\n",
       "  Session > Set Working Directory > To Source File Location\n",
       "e rode este arquivo de novo.")
setwd(.aqui)
cat("pasta do projeto:", getwd(), "\n\n")

# --- roda --------------------------------------------------------------------
SWEEP_ARGS <- c("E1", "--runs", "5", "--out", "results/timing/E1")
source("experiments/run_sweep.R")
