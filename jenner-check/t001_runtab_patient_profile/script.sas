/* Adapted from "Profil Patient/Profil Patient bis.sas" (dadi-abel/Profil-Patient),
   study AB19001 (ALS trial) patient profile generator.

   Kept unmodified from the source: the sort/join pipeline that builds the
   FIND and DEMO report tables, the ODS style + table PROC TEMPLATE
   definitions, and the %runtab(x) macro body (the per-patient RTF profile,
   including its "file print ods=(template=..., columns=(...)); put _ods_;"
   output-object technique).

   Substituted for this bundle: the AB19001 clinical extract libname is
   replaced by seven small inline DATA steps (Rep_ifc_dm, Rep_vs, Rep_alsfrs,
   Rep_fvc, Rep_cm, Rep_mh_le, Rep_vd) shaped like the columns %runtab reads,
   and the hardcoded "M:\...\data out\<id>.rtf" Windows path becomes a
   relative "./<id>.rtf". Everything downstream is the author's own logic. */

/* ---- mock clinical extract (stands in for LIBNAME AB19001) ---- */

data Rep_ifc_dm;
	length SUBJID $16 SEX $1 ETHINICITY $20;
	input SUBJID $ AGEBIS SEX $ ETHINICITY $ STUDYID $ SITEID $;
	datalines;
AB19001-001 54 M Caucasian AB19001 FR-01
AB19001-002 61 F Caucasian AB19001 FR-01
AB19001-003 47 M Asian     AB19001 IT-01
;
run;

data Rep_vs;
	length SUBJID $16 SUBJEVENTNAME $12 COUNTRYID $2 SITEID $6 WEIGHTU $4 STUDYID $8;
	input SUBJID $ SUBJEVENTNAME $ COUNTRYID $ SITEID $ HEIGHT WEIGHT BMI WEIGHTU $ STUDYID $;
	datalines;
AB19001-001 SCREENING FR FR-01 172 78.5 26.5 kg AB19001
AB19001-001 BASELINE  FR FR-01 172 77.9 26.3 kg AB19001
AB19001-002 SCREENING FR FR-01 165 61.2 22.5 kg AB19001
AB19001-002 BASELINE  FR FR-01 165 60.8 22.3 kg AB19001
AB19001-003 SCREENING IT IT-01 180 82.0 25.3 kg AB19001
AB19001-003 BASELINE  IT IT-01 180 81.4 25.1 kg AB19001
;
run;

data Rep_alsfrs;
	length SUBJID $16 SUBJEVENTNAME $12;
	input SUBJID $ SUBJEVENTNAME $ ALSFRSSCR;
	datalines;
AB19001-001 SCREENING 38
AB19001-001 BASELINE  37
AB19001-002 SCREENING 41
AB19001-002 BASELINE  40
AB19001-003 SCREENING 33
AB19001-003 BASELINE  32
;
run;

data Rep_fvc;
	length SUBJID $16 SUBJEVENTNAME $12;
	input SUBJID $ SUBJEVENTNAME $ FVCTVAIR1 FVCPVAL1 FVCTVAIR2 FVCPVAL2 FVCTVAIR3 FVCPVAL3;
	datalines;
AB19001-001 BASELINE 3.1 88 3.2 90 3.0 86
AB19001-002 BASELINE 2.4 79 2.5 81 2.3 77
AB19001-003 BASELINE 3.6 94 3.7 96 3.5 92
;
run;

data Rep_cm;
	length SUBJID $16 CMTRT $20 CMINDC $20 CMROUTE $10 CMDOSEU $10 CMDOSEFRQ $10
	       CMSTDAT $10 CMENDAT $10 CMONGO $20 CMPRIOR $20 CMREAS $20;
	input SUBJID $ CMNUM CMTRT $ CMINDC $ CMROUTE $ CMDOSE CMDOSEU $ CMDOSEFRQ $
	      CMSTDAT $ CMENDAT $ CMONGO $ CMPRIOR $ CMREAS $;
	datalines;
AB19001-001 1 Riluzole ALS Oral 50 mg BID 2021-01-05 . Ongoing Prior Standard
AB19001-002 1 Baclofen Spasticity Oral 10 mg TID 2021-02-10 . Ongoing Prior Standard
AB19001-003 1 Riluzole ALS Oral 50 mg BID 2021-03-01 . Ongoing Prior Standard
;
run;

data Rep_mh_le;
	length SUBJID $16 SUBJPARENTEVENTNAME $12 MHTERM $20 MHSTDAT $10 MHONGO $10 MHENDAT $10 MHCONTRT $20;
	input SUBJID $ SUBJPARENTEVENTNAME $ MHTERM $ MHSTDAT $ MHONGO $ MHENDAT $ MHCONTRT $;
	datalines;
AB19001-001 SCREENING Hypertension 2018-04-01 Yes . Lisinopril
AB19001-002 SCREENING Asthma       2015-09-12 Yes . Albuterol
AB19001-003 SCREENING Diabetes     2019-11-20 Yes . Metformin
;
run;

data Rep_vd;
	length SUBJID $16 STUDYID $8 SITEID $6;
	input SUBJID $ STUDYID $ SITEID $;
	datalines;
AB19001-001 AB19001 FR-01
AB19001-002 AB19001 FR-01
AB19001-003 AB19001 IT-01
;
run;

/* ---- from here on: the author's own pipeline, unmodified logic ---- */

proc sort data = Rep_cm out=Rep_cm_s;
	by SUBJID;
run;
proc sort data = Rep_alsfrs out=Rep_alsfrs_s;
	by SUBJID;
run;
proc sort data = Rep_fvc out=Rep_fvc_s;
	by SUBJID;
run;
proc sort data = Rep_vs out=Rep_vs_s;
	by SUBJID;
run;

proc sql;
	create table test as
	select distinct E.*
	from

	(select distinct A.SUBJID, A.SUBJEVENTNAME, A.WEIGHT, A.WEIGHTU, B.ALSFRSSCR
	from Rep_vs_s as a left join Rep_alsfrs_s as b
	on a.SUBJID=b.SUBJID and a.SUBJEVENTNAME=b.SUBJEVENTNAME)E
	;
quit;

proc sort data = test out=testBIS;
	by SUBJID;
run;

proc sql;
	create table testBIS1 as
	select SUBJID, SUBJEVENTNAME, WEIGHT, WEIGHTU, ALSFRSSCR,
	case			when SUBJEVENTNAME='BASELINE' then '0'
					when SUBJEVENTNAME='SCREENING' then '-1'
					when SUBJEVENTNAME='FINAL VISIT' then '52'
					when SUBJEVENTNAME like 'W%' then substr(SUBJEVENTNAME,3,2)
					end as ORDRE
	from testBIS a
	order by SUBJID, ORDRE desc;
quit;

/* turn to characters the weight of patient for the ODS print */
data FIND;
	set testBIS1;
	LENGTH WEIGHTUC $15.;
	WEIGHTC = put(WEIGHT,15.1);
	WEIGHTUC = WEIGHTU;
	ALSFRSSCRC = put(ALSFRSSCR,15.1);
run;

proc sort data=Rep_vd out=Rep_vd_s ; by SUBJID; run;
data Rep_vd_s;
	set Rep_vd_s;
	if first.SUBJID;
	by SUBJID;
	keep STUDYID SITEID SUBJID;
run;

proc sort data=Rep_vs out=Rep_vs_first ; by STUDYID SUBJID; run;
data Rep_vs_first;
	set Rep_vs_first;
	if first.SUBJID;
	by SUBJID;
run;

/* created a height table */
proc sql;
	create table taille
	as select SUBJID, HEIGHT from Rep_vs_first where SUBJEVENTNAME="SCREENING"
	order by SUBJID;
quit;

/* created a weight table */
data poids;
	set Rep_vs_first;
	if last.SUBJID;
	by SUBJID;
	keep SUBJID WEIGHT BMI;
run;

/* make a join */
data DEMO;
	merge Rep_ifc_dm  taille poids;
	AGEBISC = put(AGEBIS,15.);
	HEIGHTC = put(HEIGHT,15.1);
	WEIGHTC = put(WEIGHT,15.1);
	BMIC = put(BMI,15.2);
	by SUBJID;
	keep SITEID SUBJID AGEBIS SEX ETHINICITY HEIGHT WEIGHT BMI AGEBISC HEIGHTC WEIGHTC BMIC;
run;

/* prev/current CM split into two tables, as in Profil Patient Detachement.sas */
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

proc sql;
create table Rep_fvc_by_group as
select *,
case			when SUBJEVENTNAME='BASELINE' then '0'
				when SUBJEVENTNAME='SCREENING' then '-1'
				when SUBJEVENTNAME='FINAL VISIT' then '52'
				when SUBJEVENTNAME like 'W%' then substr(SUBJEVENTNAME,3,2)
				end as ORDRE
from Rep_fvc_s a
order by SUBJID, ORDRE desc;
quit;

data Rep_fvc_by_group;
	set Rep_fvc_by_group;
	FVCTVAIR1C = put(FVCTVAIR1,15.1);
	FVCPVAL1C = put(FVCPVAL1,15.1);
	FVCTVAIR2C = put(FVCTVAIR2,15.1);
	FVCPVAL2C = put(FVCPVAL2,15.1);
	FVCTVAIR3C = put(FVCTVAIR3,15.1);
	FVCPVAL3C = put(FVCPVAL3,15.1);
run;

/* STEP 1: define the style template */

ods path work.templat(write) sasuser.templat(update) sashelp.tmplmst(read);
proc template;
	define style Styles.Profile / store=work.templat(write);
	parent = styles.rtf;
	style Body from Body /
	leftmargin = 1.0in rightmargin = 1.0in topmargin = 1.0in
	bottommargin = 1.0in rules=none frame=void;
	style Table from Output /
	frame = void rules = none cellspacing = 0 cellpadding = 3pt;
	end;
run;

/* STEP 2: define the table templates */

proc template;
	define table Rep_vd_tab / store=templat;
	column StudyNumber STUDYID SiteNumber SITEID PatientNumber SUBJID;
		define column StudyNumber;
			compute as 'Study Number: ';
			print_headers=OFF;
			just=left;
			style=RowHeader{CellWidth=1in};
		end;
		define column STUDYID;
			print_headers=OFF;
			just=center;
			style=Cell {CellWidth=0.75in};
		end;
		define column SiteNumber;
			compute as 'Site Number: ';
			print_headers=OFF;
			just=left;
			style=RowHeader{CellWidth=1.25in};
		end;
		define column SITEID;
			print_headers=OFF;
			just=center;
			style=Cell{CellWidth=0.75in};
		end;
		define column PatientNumber;
			compute as 'Patient Number: ';
			print_headers=OFF;
			just=left;
			style=RowHeader{CellWidth=1.25in};
		end;
		define column SUBJID;
			print_headers=OFF;
			just=center;
			style=Cell{CellWidth=1in};
		end;
		newpage=off;
		center=off;
		balance=off;
	end;

	define table DEMO_tab / store=templat;
	column AgeLab AGEBISC Gender SEX HgtLab HEIGHT LabBMI BMIC;
		define column AgeLab;
			compute as 'Age (yrs): ';
			print_headers=OFF;
			just=left;
			style=RowHeader{CellWidth=0.75in};
		end;
		define column AGEBISC;
			print_headers=OFF;
			just=center;
			style=Cell{CellWidth=0.5in};
		end;
		define column Gender;
			compute as 'Gender: ';
			print_headers=OFF;
			just=left;
			style=RowHeader{CellWidth=0.75in};
		end;
		define column SEX;
			print_headers=OFF;
			just=center;
			style=Cell{CellWidth=0.75in};
		end;
		define column HgtLab;
			compute as 'Height (cm): ';
			print_headers=OFF;
			just=left;
			style=RowHeader{CellWidth=1in};
		end;
		define column HEIGHT;
			print_headers=OFF;
			just=left;
			style=Cell{CellWidth=0.75in};
		end;
		define column LabBMI;
			compute as 'BMI (kg/m2): ';
			print_headers=OFF;
			just=left;
			style=RowHeader{CellWidth=0.9in};
		end;
		define column BMIC;
			print_headers=OFF;
			just=center;
			style=Cell{CellWidth=0.75in};
		end;
		newpage=off;
		center=off;
		balance=off;
	end;

	define table FIND_tab / store=templat;
		dynamic _HEAD;
		column SUBJEVENTNAME WEIGHTC WEIGHTUC ALSFRSSCRC ;
		define header hdr1;
			text _HEAD;
			space=1;
			just=left;
			style=ColumnHeader;
		end;
		define column SUBJEVENTNAME;
			header="Event Name:";
			print_headers=ON;
			just=center;
			style=Cell{CellWidth=1.2in};
			generic=on;
		end;
		define column WEIGHTC;
			header="Weight:";
			print_headers=ON;
			just=center;
			style=Cell{CellWidth=1in};
			generic=on;
		end;
		define column WEIGHTUC;
			header="Unit Weight:";
			print_headers=ON;
			just=center;
			style=Cell{CellWidth=1.2in};
			generic=on;
		end;
		define column ALSFRSSCRC;
			header="ALSFRS Score:";
			print_headers=ON;
			just=center;
			style=Cell{CellWidth=1.2in};
			generic=on;
		end;
		newpage=off;
		center=off;
		balance=off;
	end;
run;

options orientation=portrait nodate nonumber missing=' ' nocenter
papersize=letter leftmargin=1in rightmargin=1in topmargin=1in
bottommargin=1in;
ods escapechar="~";

*** MACRO RUNTAB(x) will run a single patient profile for USUBJID=x ***;
%macro runtab(x);
	title ;
	footnote;
	ods listing close;

	proc sql ;
		select compress(SUBJID) into :USUBJID from Rep_ifc_dm where SUBJID="&x";
	quit;

	filename _rtf_ "./%sysfunc(compress(&USUBJID)).rtf";
	ods rtf file=_rtf_ newfile=none nokeepn startpage=no record_separator=none
	headery=770 footery=770 STYLE=Rtf;
	title1 j=L "Patient Profile &x";

	** Patient-Level Table **;
	ods rtf anchor='PatientInfo';
	data _NULL_;
		set Rep_ifc_dm;
		where SUBJID="&x";
		file print ods=(template='Rep_vd_tab'
		columns=( STUDYID SITEID SUBJID ));
		put _ods_;
	run;

	** Demographics **;
	ods rtf anchor='Demographics';
	data _NULL_;
		merge DEMO;
		by SUBJID;
		where SUBJID="&x";

		if not missing(AGEBISC) then AGEBISC=AGEBISC;
		else AGEBISC='Unknown';

		if not missing(SEX) then SEX=SEX;
		else SEX='Unknown';

		if not missing(BMIC) then BMIC=BMIC;
		else BMIC='Unknown';

		file print ods=(template='DEMO_tab'
		columns=(AGEBISC SEX HEIGHT BMIC));
		put _ods_;
	run;

	** ALS Functional Rating Scale - Revised and weight Values **;
	ods rtf anchor='ALSFRS_WEIGHT';
	data _NULL_ ;
		set FIND;
		where SUBJID="&x";

		if not missing(WEIGHTUC) then WEIGHTUC=WEIGHTUC;
		else WEIGHTUC='Unknown';

		if not missing(WEIGHTC) then WEIGHTC=WEIGHTC;
		else WEIGHTC='Unknown';

		if not missing(ALSFRSSCRC) then ALSFRSSCRC=ALSFRSSCRC;
		else ALSFRSSCRC='Unknown';

		file print ods=(template='FIND_tab'
		dynamic=( _HEAD="ALS Functional Rating Scale - Revised and weight Values:" )
		columns=( SUBJEVENTNAME = SUBJEVENTNAME (generic=on)
		WEIGHTC = WEIGHTC (generic=on)
		WEIGHTUC = WEIGHTUC (generic=on)
		ALSFRSSCRC = ALSFRSSCRC (generic=on)));
		put _ods_;
	run;

	ods rtf close;
	ods listing;
%mend runtab;

/* create a patient list, as in the source file */
PROC SQL NOPRINT;
	SELECT DISTINCT SUBJID INTO: PatientNumber SEPARATED BY ','
	FROM Rep_vd;
quit;

%runtab(AB19001-001);
%runtab(AB19001-002);
