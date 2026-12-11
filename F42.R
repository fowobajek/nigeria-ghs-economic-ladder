#!/usr/bin/env Rscript
# Nigeria GHS-Panel Wave 5 | F42 | Standalone SAP implementation | v0.3 | 2026-12-11
study <- "F42"
# Public copy omits the private audit targets in record() calls.
# Run from any directory. Each script includes all of its own derivation and validation code.
args <- commandArgs(trailingOnly = TRUE)
test <- identical(args, "--self-test")
if (!test && (length(args) < 3 || args[1] != "--run" || length(args) > 4)) {
  cat("Usage: Rscript study.R --self-test\n",
      "       Rscript study.R --run RELEASE_DIRECTORY NEW_OUTPUT_DIRECTORY [OPTIONAL_STUDY_INPUT]\n")
  quit(status = if (length(args) && !identical(args, "--help")) 2 else 0)
}
if (!requireNamespace("haven", quietly = TRUE)) stop("Install the haven package.")
stopifnot(length(args) != 4 || study %in% c("F07","F15"))
frame <- NULL
psus <- NULL
design_df <- NA_integer_
read_log <- list()
checks <- list()
linkage <- list()
estimates <- list()
record <- function(label, actual, expected = NA_real_) {
  checks[[length(checks)+1L]] <<- data.frame(check=label, observed=actual, audited=expected)
  if (!test && is.finite(expected) && actual != expected)
    stop(sprintf("%s: observed %s, expected %s for v03. Reconcile release or derivation.", label, actual, expected))
}
read_module <- function(name) {
  path <- file.path(input, paste0(name, ".sav"))
  if (!file.exists(path)) stop("Missing input: ", path)
  read_log[[name]] <<- data.frame(file=basename(path), md5=unname(tools::md5sum(path)))
  as.data.frame(haven::read_sav(path, user_na=FALSE))
}
save_table <- function(x, name) write.csv(x, file.path(stage, paste0(name,".csv")), row.names=FALSE, na="")
keys <- function(x, cols) {
  stopifnot(all(cols %in% names(x)), !anyNA(x[cols]))
  do.call(paste, c(unname(as.list(x[cols])), sep="/"))
}
join <- function(x, y, cols, add, label) {
  stopifnot(all(add %in% names(y)), !any(add %in% names(x)))
  left <- keys(x,cols); right <- keys(y,cols)
  if (anyDuplicated(right)) stop(label, ": duplicated source key")
  i <- match(left,right)
  linkage[[length(linkage)+1L]] <<- data.frame(join=label, rows=nrow(x), matched=sum(!is.na(i)), unmatched=sum(is.na(i)))
  for (v in add) x[[v]] <- y[[v]][i]
  x
}
person_key <- c("hhid","indiv")
roster <- function(visit) {
  x <- read_module(paste0("sect1_",visit,"w5"))
  stopifnot(!anyDuplicated(keys(x,person_key)))
  x[x$NEWMEMBER %in% 1 | (x$NEWMEMBER %in% 0 & x$s1q4 %in% 1),,drop=FALSE]
}
binary <- function(x) ifelse(x %in% 1,1,ifelse(x %in% 2,0,NA_real_))
nonneg <- function(x) is.finite(x) & x >= 0
init_frame <- function() {
  cv <- read_module("secta_plantingw5")
  stopifnot(!anyDuplicated(keys(cv,"hhid")))
  f <- cv[is.finite(cv$wt_cross_wave5) & cv$wt_cross_wave5>0,,drop=FALSE]
  f$ps <- keys(f,c("strata","cluster"))
  psus <<- unique(f[c("ps","strata")])
  counts <- table(psus$strata)
  stopifnot(all(counts >= 2))
  design_df <<- nrow(psus) - length(counts)
  record("Positive-weight households",nrow(f))
  record("Original planting PSUs",nrow(psus))
  record("Full-design degrees of freedom",design_df)
  frame <<- f
}
design_fields <- function(x) {
  i <- match(x$hhid,frame$hhid)
  x$w <- frame$wt_cross_wave5[i]
  x$ps <- frame$ps[i]
  x
}

analyse <- function() {
  r <- roster("harvest"); mm <- read_module("sect3a_harvestw5"); cv <- read_module("secta_harvestw5")
  mm$module_designation <- mm$mm_respondent
  items <- list(s3aqm1=1:2,s3aqm2=1:2,s3aqm3=1:2,s3aqm4a=1:10,s3aqm4b=1:10,
    s3aqm4c=1:10,s3aqm4d=1:10,s3aqm5=1:4,s3aqm6a=1:3,s3aqm6b=1:3,s3aqm6c=1:3,s3aqm7=1:5)
  d <- join(r,mm,person_key,c("module_designation","s3aqm0",names(items)),"roster to supplement")
  if (!identical(as.numeric(d$mm_respondent),as.numeric(d$module_designation))) stop("Designation differs by source")
  cv$mixed_cover <- cv$mmhh
  d <- design_fields(join(d,cv,"hhid","mixed_cover","roster to harvest cover"))
  flag <- d$mm_respondent %in% 1
  stopifnot(!anyDuplicated(d$hhid[flag]),all(d$mixed_cover[flag] %in% 1))
  record("Designated respondents",sum(flag))
  undesignated <- setdiff(cv$hhid[cv$mixed_cover %in% 1],d$hhid[flag])
  record("Mixed-mode cover households with no designated current person",length(undesignated))
  if(test) stopifnot(identical(as.numeric(undesignated),48))
  record("Missing designation among new current members",sum(is.na(d$mm_respondent) & d$NEWMEMBER %in% 1))
  record("Climate risk explicitly unknown",sum(flag & d$s3aqm0 %in% 1 & d$s3aqm7 %in% 99))
  self <- flag & d$s3aqm0 %in% 1
  record("Direct respondents",sum(self))
  allitems <- Reduce("&",lapply(names(items),function(v) d[[v]] %in% items[[v]])) & self
  record("Complete on twelve substantive items",sum(allitems))
  age15 <- nonneg(d$s1q6) & d$s1q6>=15
  record("Age 15+ complete on twelve items",sum(allitems & age15))
  variables <- c(current_self="s3aqm4a",future_referent_uncertain="s3aqm4d")
  footnote <- c(current_self="Q4a asks about the respondent today.",
    future_referent_uncertain="Published Q4d asks about the household in five years; the release label refers to the respondent. Deployed wording is unverified.")
  item_label <- c(current_self="Current self-placement",future_referent_uncertain="Five-year placement, referent uncertain")
  results <- list()
  influence <- list()
  for(label in names(variables)) {
    v <- variables[[label]]
    value <- d[[v]]
    valid <- self & value %in% 1:10
    record(paste(label,"direct respondents with valid step"),sum(valid))
    record(paste(label,"age 15+"),sum(valid & age15))
    stopifnot(!anyNA(d$ps[valid]))
    clusters <- unique(d$ps[valid])
    record(paste(label,"original PSUs"),length(clusters))
    for(g in c("all","age15plus")) {
      domain <- if(g=="all") valid else valid & age15
      n <- sum(domain)
      counts <- tabulate(as.integer(value[domain]),nbins=10)
      stopifnot(sum(counts)==n,n>0)
      results[[length(results)+1L]] <- data.frame(item=v,referent=label,label=item_label[[label]],note=footnote[[label]],domain=g,
        role=if(label=="current_self" && g=="all") "primary" else "secondary",
        step=1:10,numerator=counts,denominator=n,percent=100*counts/n)
      if(g=="all") {
        bounds <- data.frame(item=v,label=item_label[[label]],note=footnote[[label]],step=1:10,designated=sum(flag),observed=n,
          missing=sum(flag)-n,lower_percent=100*counts/sum(flag),
          upper_percent=100*(counts+sum(flag)-n)/sum(flag))
        save_table(bounds,paste0(v,"_designated_bounds"))
      }
    }
    for(j in 1:10) {
      full <- mean(value[valid]==j)*100
      leave <- vapply(clusters,function(ps) {
        keep <- valid & !(d$ps %in% ps)
        if(any(keep)) mean(value[keep]==j)*100 else NA_real_
      },numeric(1))
      span <- if(any(is.finite(leave))) range(leave,na.rm=TRUE) else c(NA_real_,NA_real_)
      influence[[length(influence)+1L]] <- data.frame(item=v,label=item_label[[label]],note=footnote[[label]],step=j,PSUs=length(clusters),
        full=full,minimum=span[1],maximum=span[2],max_abs_change=max(abs(span-full)))
    }
  }
  marginals <- do.call(rbind,results)
  save_table(marginals,"ladder_marginals")
  save_table(do.call(rbind,influence),"delete_one_PSU_range")
  ancillary <- list()
  for(v in setdiff(names(items),variables)) {
    codes <- items[[v]]
    if(v=="s3aqm7") codes <- c(codes,99)
    counts <- vapply(codes,function(code) sum(self & d[[v]] %in% code),integer(1))
    ancillary[[v]] <- data.frame(item=v,response=c(as.character(codes),"missing/invalid"),
      count=c(counts,sum(self)-sum(counts)),denominator=sum(self))
  }
  save_table(do.call(rbind,ancillary),"other_item_counts")
  if(test) {
    present <- self & d$s3aqm4a %in% 1:10
    expected <- self & d$s3aqm4d %in% 1:10
    future_rows <- marginals$item=="s3aqm4d"
    stopifnot(all(marginals$label[future_rows]=="Five-year placement, referent uncertain"),
      all(grepl("household",marginals$note[future_rows])))
    stopifnot(any(present & !expected),any(!present & expected),
      sum(present)!=sum(expected),
      all(marginals$denominator[marginals$role=="primary"]==sum(present)),
      any(marginals$step==10 & marginals$numerator>0))
  }
}

# Standalone fictional fixture. Source records are written to R's temporary
# directory as SPSS files, so self-test exercises the actual reader and joins.
make_fixture <- function() {
  cv <- data.frame(hhid=1:48,cluster=rep(1:8,each=6),strata=rep(1:2,each=24),
    wt_cross_wave5=1+((1:48)%%3)/4,sector=1+(1:48)%%2,interview_result=1,zone=rep(1:2,each=24))
  save_sav <- function(name,x) haven::write_sav(x,file.path(input,paste0(name,".sav")))
  save_sav("secta_plantingw5",cv)
  p <- cv[rep(1:48,each=3),c("hhid","zone","sector")]
  p$indiv <- rep(1:3,48); p$NEWMEMBER <- as.numeric(p$indiv==3); p$s1q4 <- ifelse(p$NEWMEMBER==0,1,NA_real_)
  p$s1q2 <- 1+(p$hhid+p$indiv)%%2; p$s1q6 <- c(34,66,15)[p$indiv]
  p$s1q6[p$hhid==1 & p$indiv==1] <- 14

  cv$mmhh <- 1; cv$cluster <- cv$cluster+100
  cv$InterviewStart <- as.character(as.Date("2024-02-01")+cv$hhid%%7)
  save_sav("secta_harvestw5",cv)
  p$mm_respondent <- as.numeric(p$indiv==1 & p$hhid!=48)
  save_sav("sect1_harvestw5",p)

  a <- p[c(person_key,"mm_respondent")]; a$s3aqm0 <- ifelse(a$mm_respondent==1,ifelse(a$hhid%%17==0,2,1),NA_real_)
  ok <- a$s3aqm0 %in% 1
  for(v in c("s3aqm1","s3aqm2","s3aqm3","s3aqm5","s3aqm6a","s3aqm6b","s3aqm6c","s3aqm7"))
    a[[v]] <- ifelse(ok,1,NA_real_)
  a$s3aqm7[ok & a$hhid%%5==0] <- 99
  for(v in paste0("s3aqm4",letters[1:4])) a[[v]] <- ifelse(ok,1+(a$hhid%%10),NA_real_)
  a$s3aqm4d <- pmax(1,pmin(10,a$s3aqm4a+a$hhid%%3-1))
  direct <- which(ok)
  a$s3aqm4d[direct[1:2]] <- NA_real_
  a$s3aqm4a[direct[3]] <- NA_real_
  save_sav("sect3a_harvestw5",a)
}

run <- function() {
  if(test) {
    input <<- tempfile(paste0(study,"_fictional_")); dir.create(input)
    on.exit(unlink(input,recursive=TRUE),add=TRUE)
    make_fixture()
    destination <- file.path(input,"synthetic_results")
  } else {
    input <<- normalizePath(args[2],mustWork=TRUE)
    if(!dir.exists(input)) stop("Expected a release directory")
    destination <- path.expand(args[3])
  }
  if(file.exists(destination)) stop("Output already exists. Supply a new directory.")
  parent <- dirname(destination)
  if(!dir.exists(parent) && !dir.create(parent,recursive=TRUE)) stop("Cannot create output parent")
  stage <<- tempfile(paste0(".",study,"_"),tmpdir=parent)
  if(!dir.create(stage,mode="0700")) stop("Cannot create staging directory")
  on.exit(if(dir.exists(stage)) unlink(stage,recursive=TRUE),add=TRUE)
  diagnose <- function(e) {
    if (!test) {
      folder <- paste0(destination,"_diagnostics")
      if (file.exists(folder)) folder <- tempfile(paste0(basename(folder),"_"),tmpdir=parent)
      if (dir.create(folder,mode="0700")) {
        message("Failure diagnostics: ",folder)
        if(length(checks)) write.csv(do.call(rbind,checks),file.path(folder,"checks.csv"),row.names=FALSE)
        writeLines(conditionMessage(e),file.path(folder,"failure.txt"))
      }
    }
    stop(conditionMessage(e),call.=FALSE)
  }
  tryCatch({
  init_frame()
  if(test && study!="F42") check_engine()
  analyse()
  },error=diagnose)
  save_table(do.call(rbind,checks),"denominator_checks")
  save_table(do.call(rbind,linkage),"linkage")
  save_table(do.call(rbind,read_log),"input_manifest")
  # Freeze a per-study snapshot of the investigator-maintained history.
  history_path <- Sys.getenv("GHS_STUDY_HISTORY_CSV")
  history <- data.frame(study=study,date_utc="2026-12-11",event="protocol amendment",
    inspection_stage="before primary analysis",detail="Pre-analysis reporting and audit revision",
    basis="Final pre-analysis check",stringsAsFactors=FALSE)
  if (nzchar(history_path)) {
    ledger <- read.csv(history_path,colClasses="character",na.strings=character())
    stopifnot(all(names(history) %in% names(ledger)))
    history <- ledger[ledger$study %in% c(study,"ALL"),names(history),drop=FALSE]
    if(!nrow(history)) stop("Study history contains no entries for ",study)
  }
  save_table(history,"study_history")
  save_table(history[history$event=="deviation",,drop=FALSE],"deviation_log")
  if(length(estimates)) save_table(do.call(rbind,estimates),"survey_estimates")
  writeLines(c(paste("Study",study),"Nigeria GHS-Panel Wave 5 v03",
    paste("Execution time (UTC)",format(Sys.time(),tz="UTC",usetz=TRUE)),
    paste("Synthetic fixture",test),paste("haven",packageVersion("haven")),
    "Outputs are internal aggregate results. Review cells against the provider disclosure rules before release.",
    capture.output(sessionInfo())),file.path(stage,"run_record.txt"))
  if(file.exists(destination) || !file.rename(stage,destination)) stop("Could not commit completed outputs")
  message(if(test) paste(study,"synthetic end-to-end checks passed") else paste("Completed",study,"in",destination))
}
run()
