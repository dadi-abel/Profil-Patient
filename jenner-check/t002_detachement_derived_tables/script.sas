/* Adapted from "Profil Patient/Profil Patient Detachement.sas" (dadi-abel/Profil-Patient),
   the FVC-by-visit derivation, the ALTER TABLE MODIFY length widening on the
   Medical History and Concomitant Medication extracts, and the placeholder
   TAB / TAB1 / TAB1_BIS / TAB2 / TAB2_BIS construction (build one blank-row
   table via PROC SQL CREATE + INSERT, then broadcast it across every patient
   with a two-dataset DATA step SET) are all kept as the author wrote them.

   Substituted for this bundle: the AB19001 clinical extract libname is
   replaced by three small inline mock datasets (Rep_fvc, Rep_mh_le, Rep_cm)
   shaped like the columns this script reads, and the Reports libname (which
   pointed at an M:\ share) is dropped in favor of plain WORK tables. */

/* ---- mock clinical extract (stands in for LIBNAME AB19001) ---- */

data Rep_fvc;
	length SUBJID $16 SUBJEVENTNAME $12;
	input SUBJID $ SUBJEVENTNAME $ FVCTVAIR1 FVCPVAL1 FVCTVAIR2 FVCPVAL2 FVCTVAIR3 FVCPVAL3;
	datalines;
AB19001-001 SCREENING 3.0 85 3.1 87 2.9 84
AB19001-001 BASELINE  3.1 88 3.2 90 3.0 86
AB19001-001 W04       3.0 86 3.1 88 2.9 84
AB19001-002 SCREENING 2.3 76 2.4 78 2.2 74
AB19001-002 BASELINE  2.4 79 2.5 81 2.3 77
AB19001-003 BASELINE  3.6 94 3.7 96 3.5 92
;
run;

data Rep_mh_le;
	length SUBJID $16 SUBJPARENTEVENTNAME $12 MHTERM $8 MHSTDAT $10 MHONGO $8 MHENDAT $10 MHCONTRT $8;
	input SUBJID $ SUBJPARENTEVENTNAME $ MHTERM $ MHSTDAT $ MHONGO $ MHENDAT $ MHCONTRT $;
	datalines;
AB19001-001 SCREENING HTN     2018-04-01 Yes . Lisinopril
AB19001-002 SCREENING Asthma  2015-09-12 Yes . Albuterol
AB19001-003 SCREENING DM2     2019-11-20 Yes . Metformin
;
run;

data Rep_cm;
	length SUBJID $16 CMTRT $20 CMINDC $20 CMROUTE $10 CMDOSEU $10 CMDOSEFRQ $10
	       CMSTDAT $10 CMENDAT $10 CMONGO $8 CMPRIOR $8 CMREAS $20;
	input SUBJID $ CMNUM CMTRT $ CMINDC $ CMROUTE $ CMDOSE CMDOSEU $ CMDOSEFRQ $
	      CMSTDAT $ CMENDAT $ CMONGO $ CMPRIOR $ CMREAS $;
	datalines;
AB19001-001 1 Riluzole ALS Oral 50 mg BID 2021-01-05 . Yes No Standard
AB19001-002 1 Baclofen Spasticity Oral 10 mg TID 2021-02-10 . Yes No Standard
AB19001-003 1 Riluzole ALS Oral 50 mg BID 2021-03-01 . Yes No Standard
;
run;

data Rep_vd;
	length SUBJID $16;
	input SUBJID $;
	datalines;
AB19001-001
AB19001-002
AB19001-003
;
run;

/* ---- from here on: the author's own pipeline, unmodified logic ---- */

/* build the visit-ordered FVC-by-group table, last 5 visits per patient */
proc sql;
	create table Rep_fvc_ord as
	select *,
	case			when SUBJEVENTNAME='BASELINE' then '0'
					when SUBJEVENTNAME='SCREENING' then '-1'
					when SUBJEVENTNAME='FINAL VISIT' then '52'
					when SUBJEVENTNAME like 'W%' then substr(SUBJEVENTNAME,3,2)
					end as ORDRE
	from Rep_fvc a
	order by SUBJID, ORDRE desc;
quit;

data Rep_fvc_by_group;
	set Rep_fvc_ord;
	FVCTVAIR1C = put(FVCTVAIR1,15.1);
	FVCPVAL1C = put(FVCPVAL1,15.1);
	FVCTVAIR2C = put(FVCTVAIR2,15.1);
	FVCPVAL2C = put(FVCPVAL2,15.1);
	FVCTVAIR3C = put(FVCTVAIR3,15.1);
	FVCPVAL3C = put(FVCPVAL3,15.1);
	by SUBJID;

	retain n;
	if first.SUBJID then do;
		n = 1;
		output;
	end;
	else if n lt 5 then do;
		n = n + 1;
		output;
	end;
	drop n ORDRE;
run;

/* medical history (LE) */
proc sort data = Rep_mh_le out=Rep_mh_le_s;
	by SUBJID;
run;

/* changing the length of a character variable */
proc sql;
alter table Rep_mh_le_s
  modify MHONGO char(20) format=$20.,
		MHCONTRT char(20) format=$20.;
quit;

/* prev/current CM */
proc sort data = Rep_cm out=Rep_cm_s;
	by SUBJID;
run;

/* changing the length of a character variable */
proc sql;
alter table Rep_cm_s
  modify CMONGO char(20) format=$20.,
		CMPRIOR char(20) format=$20.;
quit;

/* section rep_cm en deux tables */
proc sql;
create table Rep_cm1 as
select SUBJID, CMNUM,put(CMNUM, 24.) AS CMNUM1, CMTRT, CMINDC, CMROUTE, CMDOSE,put(CMDOSE, 24.) AS CMDOSE1, CMDOSEU
from Rep_cm_s;
quit;

proc sql;
create table Rep_cm2 as
select SUBJID, CMDOSEFRQ, CMSTDAT, CMENDAT, CMONGO, CMPRIOR, CMREAS
from Rep_cm_s;
quit;

/* creer une structure de table (table vide) */
proc sql;
   create table TAB (CIOMS char(255),
                      HOSPTAL_RECORDS_REPORT char(32),
                      ENCALS char(32),
					  REVIEWER_S char(32));
quit;

proc sql ;
   insert into TAB (CIOMS , HOSPTAL_RECORDS_REPORT, ENCALS, REVIEWER_S)
   values (' ', ' ', ' ', ' ')
   ;
quit ;

PROC SQL ;
	CREATE TABLE PT_LIST AS
	SELECT DISTINCT SUBJID
	FROM Rep_vd;
quit;

/* make a join: broadcast the single blank TAB row across every patient */
DATA TAB1(KEEP=SUBJID CIOMS );
SET PT_LIST TAB;
run;

DATA TAB1_BIS(KEEP=SUBJID HOSPTAL_RECORDS_REPORT );
SET PT_LIST TAB;
run;

DATA TAB2(KEEP=SUBJID ENCALS);
SET PT_LIST TAB;
run;

DATA TAB2_BIS(KEEP=SUBJID REVIEWER_S);
SET PT_LIST TAB;
run;

proc print data=Rep_fvc_by_group noobs;
	title 'FVC by group (last up to 5 visits per patient)';
run;

proc print data=TAB1 noobs;
	title 'TAB1 broadcast join result';
run;
