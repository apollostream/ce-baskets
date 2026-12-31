source("R/load.R"); library(parallel)
t<-proc.time(); setDTthreads(2)
f<-mclapply(2021:2025,function(y)load_fmli(y),mc.cores=5); f<-rbindlist(f); setorder(f,NEWID,-pkg); f<-unique(f,by="NEWID"); saveRDS(f,"data/derived/fmli.rds",compress=FALSE)
g<-function(y){m<-read_ce("intrvw",y,"mtbi",c("NEWID","UCC","REF_YR","REF_MO","COST","PUBFLAG")); i<-read_ce("intrvw",y,"itbi",c("NEWID","UCC","REFYR","REFMO","VALUE","PUBFLAG")); setnames(i,c("REFYR","REFMO","VALUE"),c("REF_YR","REF_MO","COST"));d<-rbind(m,i,use.names=TRUE)
 d[,pkg:=y]; d[,.(cost=sum(as.numeric(COST),na.rm=TRUE)),by=.(NEWID,ucc=UCC,ref_year=as.integer(REF_YR),ref_month=as.integer(REF_MO),pkg)]}
e<-rbindlist(mclapply(2021:2025,g,mc.cores=3)); k<-e[,.(pkg=max(pkg)),NEWID]; e<-e[k,on=c("NEWID","pkg")]; saveRDS(e,"data/derived/exp.rds",compress=FALSE)

