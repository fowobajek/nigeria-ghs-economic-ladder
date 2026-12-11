#!/usr/bin/env Rscript
# Use a private results directory or the reviewed aggregate display file.
study <- "F42"
a <- commandArgs(trailingOnly=TRUE)
if(length(a)!=2L) stop("Supply the results directory or aggregate CSV, then a new figure directory.")
dest <- a[2]
if(file.exists(dest) || !dir.create(dest,recursive=TRUE,mode="0700")) stop("Choose a new directory")
src <- function(file) read.csv(file,colClasses="character",check.names=FALSE,na.strings=NULL)
if(dir.exists(a[1])){
  loadcsv <- function(f) src(file.path(a[1],paste0(f,".csv")))
  s <- loadcsv("ladder_marginals")
  s <- s[s$domain=="all",]
  z <- loadcsv("delete_one_PSU_range")
  h <- rbind(loadcsv("s3aqm4a_designated_bounds"),loadcsv("s3aqm4d_designated_bounds"))
  id <- function(v) paste(v$item,v$step,sep="_")
  stopifnot(nrow(s)==20,setequal(id(s),id(h)),setequal(id(s),id(z)))
  d <- data.frame(study=study,key=id(s),s[,c("label","step","numerator","denominator","percent")],
          h[match(id(s),id(h)),c("lower_percent","upper_percent")],
          z[match(id(s),id(z)),c("minimum","maximum","max_abs_change")])
} else d <- src(a[1])
stopifnot(all(d$study==study),!anyDuplicated(d$key))
write.csv(d,file.path(dest,paste0(study,"_Aggregate.csv")),row.names=FALSE,na="")
ink <- "#132F42"; teal <- "#006D70"; pale <- "#D7E2E6"; warm <- "#A9471F"
pdf(file.path(dest,paste0(study,"_Figure_1.pdf")),width=7.1,height=4.1,pointsize=11,useDingbats=FALSE)
par(family="Helvetica",fg=ink,col.axis=ink,col.lab=ink,xaxs="i",yaxs="i",las=1)
s <- d[match(paste0("s3aqm4a_",1:10),d$key),]
v <- as.numeric(s$numerator)
stopifnot(sum(v)==as.numeric(s$denominator[1]))
par(mar=c(3.4,4,.4,.6))
plot.new();plot.window(xlim=c(.35,10.65),ylim=c(0,max(v)*1.14))
abline(h=pretty(c(0,v)),col=pale)
rect((1:10)-.35,0,(1:10)+.35,v,col=teal,border=NA)
text(1:10,v+max(v)*.055,v,font=2,col=ink)
axis(1,at=1:10,col=pale);axis(2,col=pale)
mtext("Current ladder step (1 lowest, 10 highest)",side=1,line=2.3)
mtext("Direct respondents",side=2,line=2.7,las=0)
invisible(dev.off())
