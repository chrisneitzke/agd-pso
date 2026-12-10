###############################################################################
#
# AGD-PSO Framework
#
# File:
#    timers.R
#
# Description:
#    Per-stage wall-clock accumulators.
#
#    Timing is OFF unless timerEnable() is called, so that runs which do not
#    need per-stage figures pay nothing. When enabled, each stage is timed
#    with Sys.time() around it and the elapsed seconds are accumulated by
#    name. Nested timers are not supported: start and stop one stage at a
#    time.
#
###############################################################################

.TIMERS <- new.env(parent = emptyenv())

###############################################################################
# Lifecycle
###############################################################################

timerEnable <- function(enabled = TRUE){

  assign("enabled", isTRUE(enabled), envir = .TIMERS)

  timerReset()

  invisible(NULL)

}

timerEnabled <- function(){

  isTRUE(mget("enabled", envir = .TIMERS, ifnotfound = list(FALSE))[[1]])

}

timerReset <- function(){

  assign("totals", list(), envir = .TIMERS)

  assign("counts", list(), envir = .TIMERS)

  assign("open",   list(), envir = .TIMERS)

  # Counters are per-run too: leaving them in place let one job's distance
  # count leak into the next one's record.
  assign("counters", list(), envir = .TIMERS)

  invisible(NULL)

}

###############################################################################
# Measurement
###############################################################################

timerStart <- function(stage){

  if(!timerEnabled()){
    return(invisible(NULL))
  }

  open <- get("open", envir = .TIMERS)

  open[[stage]] <- Sys.time()

  assign("open", open, envir = .TIMERS)

  invisible(NULL)

}

timerStop <- function(stage){

  if(!timerEnabled()){
    return(invisible(NULL))
  }

  open <- get("open", envir = .TIMERS)

  if(is.null(open[[stage]])){
    return(invisible(NULL))
  }

  elapsed <- as.numeric(
    difftime(Sys.time(), open[[stage]], units = "secs")
  )

  totals <- get("totals", envir = .TIMERS)
  counts <- get("counts", envir = .TIMERS)

  previousTotal <- if(is.null(totals[[stage]])) 0 else totals[[stage]]
  previousCount <- if(is.null(counts[[stage]])) 0 else counts[[stage]]

  totals[[stage]] <- previousTotal + elapsed
  counts[[stage]] <- previousCount + 1

  open[[stage]] <- NULL

  assign("totals", totals, envir = .TIMERS)
  assign("counts", counts, envir = .TIMERS)
  assign("open",   open,   envir = .TIMERS)

  invisible(NULL)

}

###############################################################################
# Counters (operation counts, e.g. distance evaluations)
###############################################################################

counterAdd <- function(name, n = 1){

  if(!timerEnabled()){
    return(invisible(NULL))
  }

  counters <- mget("counters", envir = .TIMERS,
                   ifnotfound = list(list()))[[1]]

  previous <- if(is.null(counters[[name]])) 0 else counters[[name]]

  counters[[name]] <- previous + n

  assign("counters", counters, envir = .TIMERS)

  invisible(NULL)

}

###############################################################################
# Reporting
###############################################################################

timerReport <- function(){

  if(!timerEnabled()){
    return(data.frame(Stage = character(),
                      Seconds = numeric(),
                      Calls = integer(),
                      stringsAsFactors = FALSE))
  }

  totals <- get("totals", envir = .TIMERS)
  counts <- get("counts", envir = .TIMERS)

  if(length(totals) == 0){
    return(data.frame(Stage = character(),
                      Seconds = numeric(),
                      Calls = integer(),
                      stringsAsFactors = FALSE))
  }

  stages <- names(totals)

  data.frame(
    Stage   = stages,
    Seconds = as.numeric(unlist(totals[stages])),
    Calls   = as.integer(unlist(counts[stages])),
    stringsAsFactors = FALSE
  )

}

counterReport <- function(){

  counters <- mget("counters", envir = .TIMERS,
                   ifnotfound = list(list()))[[1]]

  if(length(counters) == 0){
    return(data.frame(Counter = character(),
                      Value = numeric(),
                      stringsAsFactors = FALSE))
  }

  data.frame(
    Counter = names(counters),
    Value   = as.numeric(unlist(counters)),
    stringsAsFactors = FALSE
  )

}
