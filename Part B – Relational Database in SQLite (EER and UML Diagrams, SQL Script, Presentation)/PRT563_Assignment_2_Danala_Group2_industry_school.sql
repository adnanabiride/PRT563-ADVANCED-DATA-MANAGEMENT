/* ==========================================================================
   PRT563 Advanced Data Management - Assignment 2
   Group 2
   The Industry School: Consolidated School Administration Database
   Target DBMS: SQLite 3 (developed and tested in SQLiteStudio)

   FILE CONTENTS
     PART 1  Session settings and teardown
     PART 2  DDL - CREATE TABLE statements
     PART 3  DML - INSERT statements (synthetic sample data)
     PART 4  DDL/DML - ALTER, UPDATE and DROP demonstrations
     PART 5  Derived-attribute views
     PART 6  Query use cases 1-4

   NOTE ON DATA: all sample data in this script is synthetic. No real
   student, staff, guardian or employer data has been used, in line with
   the privacy limitation recorded in the Assignment 1 project plan.
   ========================================================================== */


/* ==========================================================================
   PART 1 - SESSION SETTINGS AND TEARDOWN
   --------------------------------------------------------------------------
   SQLite parses foreign keys but does not enforce them unless enforcement is
   switched on for the connection. This PRAGMA must be run in every session.
   ========================================================================== */

PRAGMA foreign_keys = ON;

/* Drop in reverse dependency order (children before parents). */
DROP TABLE IF EXISTS PAYMENT;
DROP TABLE IF EXISTS INVOICE_LINE;
DROP TABLE IF EXISTS INVOICE;
DROP TABLE IF EXISTS PLACEMENT;
DROP TABLE IF EXISTS PLACEMENT_AGREEMENT;
DROP TABLE IF EXISTS QUALIFICATION;
DROP TABLE IF EXISTS RESULT;
DROP TABLE IF EXISTS SUBJECT_ENROLMENT;
DROP TABLE IF EXISTS COURSE_OFFERING;
DROP TABLE IF EXISTS ENROLMENT;
DROP TABLE IF EXISTS SUBJECT_PREREQUISITE;
DROP TABLE IF EXISTS PROGRAM_SUBJECT;
DROP TABLE IF EXISTS VET_UNIT;
DROP TABLE IF EXISTS QCAA_SUBJECT;
DROP TABLE IF EXISTS SUBJECT;
DROP TABLE IF EXISTS TERM;
DROP TABLE IF EXISTS PROGRAM;
DROP TABLE IF EXISTS CAMPUS;
DROP TABLE IF EXISTS GUARDIANSHIP;
DROP TABLE IF EXISTS HOST_EMPLOYER;
DROP TABLE IF EXISTS GUARDIAN;
DROP TABLE IF EXISTS STAFF;
DROP TABLE IF EXISTS STUDENT;
DROP TABLE IF EXISTS PERSON_PHONE;
DROP TABLE IF EXISTS PERSON;
DROP TABLE IF EXISTS BILLING_ACCOUNT;
DROP VIEW  IF EXISTS V_STUDENT_PROFILE;
DROP VIEW  IF EXISTS V_INVOICE_BALANCE;


/* ==========================================================================
   PART 2 - DDL: CREATE TABLE STATEMENTS
   --------------------------------------------------------------------------
   Every relation below is the direct mapping of a construct in the EER model.
   The mapping rule applied is named in the comment above each table.
   ========================================================================== */

/* --------------------------------------------------------------------------
   BILLING_ACCOUNT
   EER construct: CATEGORIZATION (union type). A billing account is held by a
   STUDENT, a GUARDIAN or a HOST_EMPLOYER. Mapping rule: create a relation for
   the category with its own surrogate key, then place that key as a nullable
   foreign key in each superclass relation (partial categorization).
   Created first because three later tables reference it.
   -------------------------------------------------------------------------- */
CREATE TABLE BILLING_ACCOUNT (
    account_no      CHAR(8)      NOT NULL,
    account_opened  DATE         NOT NULL,
    account_status  VARCHAR(10)  NOT NULL DEFAULT 'ACTIVE',
    CONSTRAINT PK_BILLING_ACCOUNT PRIMARY KEY (account_no),
    CONSTRAINT CK_ACCOUNT_STATUS  CHECK (account_status IN ('ACTIVE','SUSPENDED','CLOSED'))
);

/* --------------------------------------------------------------------------
   PERSON
   EER construct: strong entity type, superclass of an OVERLAPPING, TOTAL
   specialization into STUDENT, STAFF and GUARDIAN.
   The composite attribute type "name" is decomposed into given_name and
   family_name; the composite "address" into its four components (1NF).
   Age is a DERIVED attribute type and is therefore NOT stored - see the
   V_STUDENT_PROFILE view in Part 5.
   -------------------------------------------------------------------------- */
CREATE TABLE PERSON (
    person_id       CHAR(7)      NOT NULL,
    given_name      VARCHAR(40)  NOT NULL,
    family_name     VARCHAR(40)  NOT NULL,
    date_of_birth   DATE         NOT NULL,
    email           VARCHAR(80),
    street_address  VARCHAR(60),
    suburb          VARCHAR(40),
    state           CHAR(3),
    postcode        CHAR(4),
    CONSTRAINT PK_PERSON    PRIMARY KEY (person_id),
    CONSTRAINT UC_PERSON_EMAIL UNIQUE (email),
    CONSTRAINT CK_STATE     CHECK (state IN ('QLD','NSW','VIC','SA','WA','TAS','NT','ACT'))
);

/* --------------------------------------------------------------------------
   PERSON_PHONE
   EER construct: MULTIVALUED attribute type (double oval) on PERSON.
   Mapping rule: create a new relation holding the multivalued attribute type
   plus a foreign key to the owning relation. Primary key is the combination,
   because two people may share a household landline.
   -------------------------------------------------------------------------- */
CREATE TABLE PERSON_PHONE (
    person_id       CHAR(7)      NOT NULL,
    phone_number    VARCHAR(20)  NOT NULL,
    phone_type      VARCHAR(10)  NOT NULL DEFAULT 'MOBILE',
    CONSTRAINT PK_PERSON_PHONE PRIMARY KEY (person_id, phone_number),
    CONSTRAINT FK_PHONE_PERSON FOREIGN KEY (person_id) REFERENCES PERSON (person_id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT CK_PHONE_TYPE   CHECK (phone_type IN ('MOBILE','HOME','WORK'))
);

/* --------------------------------------------------------------------------
   STUDENT  -  subclass of PERSON (specialization option 1)
   The subclass key is BOTH the primary key and a foreign key to the
   superclass. account_no implements the partial CATEGORIZATION.
   -------------------------------------------------------------------------- */
CREATE TABLE STUDENT (
    person_id       CHAR(7)      NOT NULL,
    student_no      CHAR(8)      NOT NULL,
    usi             CHAR(10),
    year_level      SMALLINT     NOT NULL,
    commenced_date  DATE         NOT NULL,
    account_no      CHAR(8),
    CONSTRAINT PK_STUDENT      PRIMARY KEY (person_id),
    CONSTRAINT UC_STUDENT_NO   UNIQUE (student_no),
    CONSTRAINT UC_STUDENT_USI  UNIQUE (usi),
    CONSTRAINT FK_STUDENT_PERSON  FOREIGN KEY (person_id)  REFERENCES PERSON (person_id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT FK_STUDENT_ACCOUNT FOREIGN KEY (account_no) REFERENCES BILLING_ACCOUNT (account_no)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT CK_YEAR_LEVEL   CHECK (year_level IN (10, 11, 12))
);

/* --------------------------------------------------------------------------
   STAFF  -  subclass of PERSON. Contains a UNARY (recursive) 1:N
   relationship type: a staff member supervises zero or many staff members and
   is supervised by at most one. Mapping rule: a foreign key referring to the
   primary key of the same relation, NULL ALLOWED (the Principal has no
   supervisor).
   -------------------------------------------------------------------------- */
CREATE TABLE STAFF (
    person_id            CHAR(7)      NOT NULL,
    staff_no             CHAR(8)      NOT NULL,
    position_title       VARCHAR(50)  NOT NULL,
    employment_type      VARCHAR(12)  NOT NULL DEFAULT 'Full-time',
    blue_card_expiry     DATE,
    supervisor_person_id CHAR(7),
    CONSTRAINT PK_STAFF        PRIMARY KEY (person_id),
    CONSTRAINT UC_STAFF_NO     UNIQUE (staff_no),
    CONSTRAINT FK_STAFF_PERSON FOREIGN KEY (person_id) REFERENCES PERSON (person_id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT FK_STAFF_SUPERVISOR FOREIGN KEY (supervisor_person_id) REFERENCES STAFF (person_id)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT CK_EMPLOYMENT   CHECK (employment_type IN ('Full-time','Part-time','Casual','Contract'))
);

/* --------------------------------------------------------------------------
   GUARDIAN  -  subclass of PERSON. A person may be BOTH staff and guardian,
   which is why the specialization is OVERLAPPING (see person P1005 in the
   sample data).
   -------------------------------------------------------------------------- */
CREATE TABLE GUARDIAN (
    person_id         CHAR(7)     NOT NULL,
    preferred_contact VARCHAR(10) NOT NULL DEFAULT 'EMAIL',
    account_no        CHAR(8),
    CONSTRAINT PK_GUARDIAN        PRIMARY KEY (person_id),
    CONSTRAINT FK_GUARDIAN_PERSON FOREIGN KEY (person_id) REFERENCES PERSON (person_id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT FK_GUARDIAN_ACCOUNT FOREIGN KEY (account_no) REFERENCES BILLING_ACCOUNT (account_no)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT CK_PREF_CONTACT    CHECK (preferred_contact IN ('EMAIL','SMS','PHONE','POST'))
);

/* --------------------------------------------------------------------------
   GUARDIANSHIP
   EER construct: M:N binary relationship type between STUDENT and GUARDIAN,
   carrying its own relationship attribute types.
   Mapping rule: new relation whose primary key is the pair of foreign keys.
   -------------------------------------------------------------------------- */
CREATE TABLE GUARDIANSHIP (
    student_person_id  CHAR(7)     NOT NULL,
    guardian_person_id CHAR(7)     NOT NULL,
    relationship_type  VARCHAR(20) NOT NULL,
    is_primary_contact CHAR(1)     NOT NULL DEFAULT 'N',
    CONSTRAINT PK_GUARDIANSHIP PRIMARY KEY (student_person_id, guardian_person_id),
    CONSTRAINT FK_GSHIP_STUDENT  FOREIGN KEY (student_person_id)  REFERENCES STUDENT (person_id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT FK_GSHIP_GUARDIAN FOREIGN KEY (guardian_person_id) REFERENCES GUARDIAN (person_id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT CK_IS_PRIMARY     CHECK (is_primary_contact IN ('Y','N'))
);

/* --------------------------------------------------------------------------
   CAMPUS, PROGRAM, TERM  -  strong entity types.
   -------------------------------------------------------------------------- */
CREATE TABLE CAMPUS (
    campus_code    CHAR(4)     NOT NULL,
    campus_name    VARCHAR(40) NOT NULL,
    suburb         VARCHAR(40) NOT NULL,
    state          CHAR(3)     NOT NULL DEFAULT 'QLD',
    postcode       CHAR(4)     NOT NULL,
    opened_date    DATE,
    CONSTRAINT PK_CAMPUS      PRIMARY KEY (campus_code),
    CONSTRAINT UC_CAMPUS_NAME UNIQUE (campus_name)
);

CREATE TABLE PROGRAM (
    program_code    CHAR(6)     NOT NULL,
    program_name    VARCHAR(60) NOT NULL,
    aqf_level       SMALLINT,
    duration_terms  SMALLINT    NOT NULL,
    CONSTRAINT PK_PROGRAM      PRIMARY KEY (program_code),
    CONSTRAINT UC_PROGRAM_NAME UNIQUE (program_name),
    CONSTRAINT CK_AQF          CHECK (aqf_level IS NULL OR aqf_level BETWEEN 1 AND 6),
    CONSTRAINT CK_DURATION     CHECK (duration_terms > 0)
);

CREATE TABLE TERM (
    term_code      CHAR(6)  NOT NULL,
    academic_year  SMALLINT NOT NULL,
    term_number    SMALLINT NOT NULL,
    start_date     DATE     NOT NULL,
    end_date       DATE     NOT NULL,
    CONSTRAINT PK_TERM       PRIMARY KEY (term_code),
    CONSTRAINT UC_TERM       UNIQUE (academic_year, term_number),
    CONSTRAINT CK_TERM_NO    CHECK (term_number BETWEEN 1 AND 4),
    CONSTRAINT CK_TERM_DATES CHECK (end_date > start_date)
);

/* --------------------------------------------------------------------------
   SUBJECT  -  superclass of a TOTAL, DISJOINT specialization into
   QCAA_SUBJECT and VET_UNIT. Every subject is exactly one of the two.
   Also carries a UNARY M:N relationship type (prerequisites), mapped below.
   -------------------------------------------------------------------------- */
CREATE TABLE SUBJECT (
    subject_code   CHAR(8)     NOT NULL,
    subject_title  VARCHAR(80) NOT NULL,
    nominal_hours  SMALLINT    NOT NULL,
    subject_kind   VARCHAR(4)  NOT NULL,
    CONSTRAINT PK_SUBJECT       PRIMARY KEY (subject_code),
    CONSTRAINT UC_SUBJECT_TITLE UNIQUE (subject_title),
    CONSTRAINT CK_NOMINAL_HOURS CHECK (nominal_hours > 0),
    /* subject_kind is the DISCRIMINATING attribute type recording which
       subclass the row belongs to. It makes the disjointness constraint
       from the EER diagram partially enforceable in the relational model. */
    CONSTRAINT CK_SUBJECT_KIND  CHECK (subject_kind IN ('QCAA','VET'))
);

CREATE TABLE QCAA_SUBJECT (
    subject_code     CHAR(8)     NOT NULL,
    syllabus_year    SMALLINT    NOT NULL,
    subject_category VARCHAR(10) NOT NULL,
    CONSTRAINT PK_QCAA        PRIMARY KEY (subject_code),
    CONSTRAINT FK_QCAA_SUBJECT FOREIGN KEY (subject_code) REFERENCES SUBJECT (subject_code)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT CK_QCAA_CAT     CHECK (subject_category IN ('General','Applied','Short'))
);

CREATE TABLE VET_UNIT (
    subject_code           CHAR(8)     NOT NULL,
    uoc_code               VARCHAR(20) NOT NULL,
    training_package_code  CHAR(3)     NOT NULL,
    CONSTRAINT PK_VET         PRIMARY KEY (subject_code),
    CONSTRAINT UC_VET_UOC     UNIQUE (uoc_code),
    CONSTRAINT FK_VET_SUBJECT FOREIGN KEY (subject_code) REFERENCES SUBJECT (subject_code)
        ON UPDATE CASCADE ON DELETE CASCADE
);

/* --------------------------------------------------------------------------
   PROGRAM_SUBJECT  -  M:N binary relationship type between PROGRAM and
   SUBJECT, carrying is_core and sequence_no as relationship attribute types.
   -------------------------------------------------------------------------- */
CREATE TABLE PROGRAM_SUBJECT (
    program_code  CHAR(6)  NOT NULL,
    subject_code  CHAR(8)  NOT NULL,
    is_core       CHAR(1)  NOT NULL DEFAULT 'Y',
    sequence_no   SMALLINT NOT NULL,
    CONSTRAINT PK_PROGRAM_SUBJECT PRIMARY KEY (program_code, subject_code),
    CONSTRAINT FK_PS_PROGRAM FOREIGN KEY (program_code) REFERENCES PROGRAM (program_code)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT FK_PS_SUBJECT FOREIGN KEY (subject_code) REFERENCES SUBJECT (subject_code)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT CK_IS_CORE    CHECK (is_core IN ('Y','N'))
);

/* --------------------------------------------------------------------------
   SUBJECT_PREREQUISITE  -  UNARY (recursive) M:N relationship type on
   SUBJECT. Mapping rule: a new relation with two NOT NULL foreign keys
   referring back to the original relation.
   -------------------------------------------------------------------------- */
CREATE TABLE SUBJECT_PREREQUISITE (
    subject_code       CHAR(8) NOT NULL,
    prerequisite_code  CHAR(8) NOT NULL,
    CONSTRAINT PK_SUBJ_PREREQ PRIMARY KEY (subject_code, prerequisite_code),
    CONSTRAINT FK_PREREQ_SUBJ FOREIGN KEY (subject_code)      REFERENCES SUBJECT (subject_code)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT FK_PREREQ_PRE  FOREIGN KEY (prerequisite_code) REFERENCES SUBJECT (subject_code)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    /* A subject cannot be its own prerequisite. */
    CONSTRAINT CK_NOT_SELF_PREREQ CHECK (subject_code <> prerequisite_code)
);

/* --------------------------------------------------------------------------
   ENROLMENT  -  M:N binary relationship type between STUDENT and PROGRAM.
   campus_code is a relationship attribute type implemented as a third
   foreign key: the campus is determined by the enrolment, not by the student
   or the program alone. This is deliberately BINARY, not ternary - see the
   design document for the justification.
   -------------------------------------------------------------------------- */
CREATE TABLE ENROLMENT (
    student_person_id CHAR(7)     NOT NULL,
    program_code      CHAR(6)     NOT NULL,
    campus_code       CHAR(4)     NOT NULL,
    enrolment_date    DATE        NOT NULL,
    enrolment_status  VARCHAR(12) NOT NULL DEFAULT 'ACTIVE',
    CONSTRAINT PK_ENROLMENT PRIMARY KEY (student_person_id, program_code),
    CONSTRAINT FK_ENROL_STUDENT FOREIGN KEY (student_person_id) REFERENCES STUDENT (person_id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT FK_ENROL_PROGRAM FOREIGN KEY (program_code)      REFERENCES PROGRAM (program_code)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT FK_ENROL_CAMPUS  FOREIGN KEY (campus_code)       REFERENCES CAMPUS (campus_code)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT CK_ENROL_STATUS  CHECK (enrolment_status IN ('ACTIVE','COMPLETED','WITHDRAWN','DEFERRED'))
);

/* --------------------------------------------------------------------------
   COURSE_OFFERING
   EER construct: TERNARY (n-ary) relationship type among SUBJECT, CAMPUS and
   TERM, AGGREGATED into a higher-level entity type so that STAFF and STUDENT
   can relate to it.
   Mapping rule for an n-ary relationship type: a new relation with N foreign
   keys forming the composite primary key. The aggregation contributes the
   extra foreign key to STAFF.
   -------------------------------------------------------------------------- */
CREATE TABLE COURSE_OFFERING (
    subject_code    CHAR(8)     NOT NULL,
    campus_code     CHAR(4)     NOT NULL,
    term_code       CHAR(6)     NOT NULL,
    lead_staff_id   CHAR(7)     NOT NULL,
    delivery_mode   VARCHAR(12) NOT NULL DEFAULT 'ON_CAMPUS',
    max_capacity    SMALLINT    NOT NULL,
    CONSTRAINT PK_OFFERING PRIMARY KEY (subject_code, campus_code, term_code),
    CONSTRAINT FK_OFF_SUBJECT FOREIGN KEY (subject_code)  REFERENCES SUBJECT (subject_code)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT FK_OFF_CAMPUS  FOREIGN KEY (campus_code)   REFERENCES CAMPUS (campus_code)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT FK_OFF_TERM    FOREIGN KEY (term_code)     REFERENCES TERM (term_code)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT FK_OFF_STAFF   FOREIGN KEY (lead_staff_id) REFERENCES STAFF (person_id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT CK_DELIVERY    CHECK (delivery_mode IN ('ON_CAMPUS','ONLINE','WORKPLACE')),
    CONSTRAINT CK_CAPACITY    CHECK (max_capacity BETWEEN 1 AND 40)
);

/* --------------------------------------------------------------------------
   SUBJECT_ENROLMENT  -  M:N relationship type between STUDENT and the
   aggregated COURSE_OFFERING. The foreign key to the offering is composite
   (three columns), because the offering is identified by the ternary key.
   -------------------------------------------------------------------------- */
CREATE TABLE SUBJECT_ENROLMENT (
    student_person_id CHAR(7)     NOT NULL,
    subject_code      CHAR(8)     NOT NULL,
    campus_code       CHAR(4)     NOT NULL,
    term_code         CHAR(6)     NOT NULL,
    enrolled_on       DATE        NOT NULL,
    se_status         VARCHAR(12) NOT NULL DEFAULT 'ENROLLED',
    CONSTRAINT PK_SUBJECT_ENROLMENT
        PRIMARY KEY (student_person_id, subject_code, campus_code, term_code),
    CONSTRAINT FK_SE_STUDENT  FOREIGN KEY (student_person_id) REFERENCES STUDENT (person_id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT FK_SE_OFFERING FOREIGN KEY (subject_code, campus_code, term_code)
        REFERENCES COURSE_OFFERING (subject_code, campus_code, term_code)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT CK_SE_STATUS   CHECK (se_status IN ('ENROLLED','COMPLETED','WITHDRAWN'))
);

/* --------------------------------------------------------------------------
   RESULT  -  1:1 relationship type with SUBJECT_ENROLMENT, existence
   dependent on it. Mapping rule for 1:1: place the foreign key in the
   existence-dependent relation and declare it NOT NULL. Here the foreign key
   IS the primary key, which also enforces the 1:1 maximum cardinality.
   -------------------------------------------------------------------------- */
CREATE TABLE RESULT (
    student_person_id   CHAR(7)     NOT NULL,
    subject_code        CHAR(8)     NOT NULL,
    campus_code         CHAR(4)     NOT NULL,
    term_code           CHAR(6)     NOT NULL,
    result_type         VARCHAR(10) NOT NULL,
    grade_letter        CHAR(1),
    competency_outcome  VARCHAR(4),
    awarded_date        DATE        NOT NULL,
    CONSTRAINT PK_RESULT PRIMARY KEY (student_person_id, subject_code, campus_code, term_code),
    CONSTRAINT FK_RESULT_SE FOREIGN KEY (student_person_id, subject_code, campus_code, term_code)
        REFERENCES SUBJECT_ENROLMENT (student_person_id, subject_code, campus_code, term_code)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT CK_RESULT_TYPE CHECK (result_type IN ('GRADE','COMPETENCY')),
    CONSTRAINT CK_GRADE       CHECK (grade_letter IS NULL OR grade_letter IN ('A','B','C','D','E')),
    CONSTRAINT CK_COMPETENCY  CHECK (competency_outcome IS NULL OR competency_outcome IN ('C','NYC')),
    /* A QCAA result carries a letter grade; a VET result carries a
       competency outcome. Exactly one of the two must be present. */
    CONSTRAINT CK_RESULT_EXCLUSIVE CHECK (
        (result_type = 'GRADE'      AND grade_letter IS NOT NULL AND competency_outcome IS NULL)
     OR (result_type = 'COMPETENCY' AND competency_outcome IS NOT NULL AND grade_letter IS NULL)
    )
);

/* --------------------------------------------------------------------------
   QUALIFICATION  -  1:1 with a completed ENROLMENT. NOT NULL foreign key on
   the existence-dependent side.
   -------------------------------------------------------------------------- */
CREATE TABLE QUALIFICATION (
    qualification_id   CHAR(8)     NOT NULL,
    student_person_id  CHAR(7)     NOT NULL,
    program_code       CHAR(6)     NOT NULL,
    qualification_name VARCHAR(60) NOT NULL,
    certificate_no     VARCHAR(20) NOT NULL,
    awarded_date       DATE        NOT NULL,
    CONSTRAINT PK_QUALIFICATION  PRIMARY KEY (qualification_id),
    CONSTRAINT UC_QUAL_CERT      UNIQUE (certificate_no),
    CONSTRAINT UC_QUAL_ENROLMENT UNIQUE (student_person_id, program_code),
    CONSTRAINT FK_QUAL_ENROLMENT FOREIGN KEY (student_person_id, program_code)
        REFERENCES ENROLMENT (student_person_id, program_code)
        ON UPDATE CASCADE ON DELETE RESTRICT
);

/* --------------------------------------------------------------------------
   HOST_EMPLOYER  -  strong entity type. Also a superclass of the
   CATEGORIZATION (an employer may hold a billing account when it sponsors a
   student's tuition).
   -------------------------------------------------------------------------- */
CREATE TABLE HOST_EMPLOYER (
    employer_abn     CHAR(11)    NOT NULL,
    employer_name    VARCHAR(60) NOT NULL,
    industry_sector  VARCHAR(40) NOT NULL,
    contact_email    VARCHAR(80),
    account_no       CHAR(8),
    CONSTRAINT PK_HOST_EMPLOYER  PRIMARY KEY (employer_abn),
    CONSTRAINT UC_EMPLOYER_NAME  UNIQUE (employer_name),
    CONSTRAINT FK_EMPLOYER_ACCOUNT FOREIGN KEY (account_no) REFERENCES BILLING_ACCOUNT (account_no)
        ON UPDATE CASCADE ON DELETE SET NULL,
    CONSTRAINT CK_ABN_LENGTH     CHECK (length(employer_abn) = 11)
);

/* --------------------------------------------------------------------------
   PLACEMENT_AGREEMENT  -  the entity type attached to the AGGREGATION.
   -------------------------------------------------------------------------- */
CREATE TABLE PLACEMENT_AGREEMENT (
    agreement_id        CHAR(8)     NOT NULL,
    signed_date         DATE        NOT NULL,
    expiry_date         DATE        NOT NULL,
    insurance_policy_no VARCHAR(20) NOT NULL,
    CONSTRAINT PK_AGREEMENT     PRIMARY KEY (agreement_id),
    CONSTRAINT UC_POLICY_NO     UNIQUE (insurance_policy_no),
    CONSTRAINT CK_AGREE_DATES   CHECK (expiry_date > signed_date)
);

/* --------------------------------------------------------------------------
   PLACEMENT
   EER construct: AGGREGATION. The M:N relationship type between STUDENT and
   HOST_EMPLOYER is aggregated into an entity type, so that a
   PLACEMENT_AGREEMENT can be attached to the participation itself rather
   than to the student or the employer alone.
   Mapping rule: the link relation gains one extra foreign key.
   -------------------------------------------------------------------------- */
CREATE TABLE PLACEMENT (
    student_person_id  CHAR(7)  NOT NULL,
    employer_abn       CHAR(11) NOT NULL,
    start_date         DATE     NOT NULL,
    end_date           DATE,
    hours_per_week     SMALLINT NOT NULL,
    agreement_id       CHAR(8)  NOT NULL,
    CONSTRAINT PK_PLACEMENT PRIMARY KEY (student_person_id, employer_abn, start_date),
    CONSTRAINT FK_PLACE_STUDENT  FOREIGN KEY (student_person_id) REFERENCES STUDENT (person_id)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT FK_PLACE_EMPLOYER FOREIGN KEY (employer_abn)      REFERENCES HOST_EMPLOYER (employer_abn)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT FK_PLACE_AGREEMENT FOREIGN KEY (agreement_id)     REFERENCES PLACEMENT_AGREEMENT (agreement_id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT CK_PLACE_HOURS CHECK (hours_per_week BETWEEN 1 AND 38),
    CONSTRAINT CK_PLACE_DATES CHECK (end_date IS NULL OR end_date > start_date)
);

/* --------------------------------------------------------------------------
   INVOICE  -  1:N from BILLING_ACCOUNT. Note that the invoice total is a
   DERIVED attribute type (the sum of its lines) and is therefore not stored;
   it is exposed through the V_INVOICE_BALANCE view in Part 5.
   -------------------------------------------------------------------------- */
CREATE TABLE INVOICE (
    invoice_no        CHAR(9)     NOT NULL,
    account_no        CHAR(8)     NOT NULL,
    student_person_id CHAR(7)     NOT NULL,
    term_code         CHAR(6)     NOT NULL,
    issue_date        DATE        NOT NULL,
    due_date          DATE        NOT NULL,
    invoice_status    VARCHAR(10) NOT NULL DEFAULT 'ISSUED',
    CONSTRAINT PK_INVOICE PRIMARY KEY (invoice_no),
    /* TWO distinct relationship types converge on INVOICE:
       BILLED_TO  - the account that must pay      (1:N from BILLING_ACCOUNT)
       RAISED_FOR - the student whose tuition it is (1:N from STUDENT)
       Separating them is what allows an employer or a guardian to pay for a
       student without the identity of the student being lost. */
    CONSTRAINT FK_INV_ACCOUNT FOREIGN KEY (account_no) REFERENCES BILLING_ACCOUNT (account_no)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT FK_INV_STUDENT FOREIGN KEY (student_person_id) REFERENCES STUDENT (person_id)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT FK_INV_TERM    FOREIGN KEY (term_code)  REFERENCES TERM (term_code)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT CK_INV_STATUS  CHECK (invoice_status IN ('ISSUED','PART_PAID','PAID','VOID')),
    CONSTRAINT CK_INV_DATES   CHECK (due_date >= issue_date)
);

/* --------------------------------------------------------------------------
   INVOICE_LINE
   EER construct: WEAK ENTITY TYPE owned by INVOICE. line_no is the PARTIAL
   KEY - line 1 is meaningless without knowing which invoice it belongs to.
   Mapping rule: the primary key is the partial key combined with the foreign
   key to the owner, and the foreign key is NOT NULL because of the existence
   dependency. In the UML class diagram this is a QUALIFIED ASSOCIATION with
   the qualifier line_no placed on the INVOICE side.
   -------------------------------------------------------------------------- */
CREATE TABLE INVOICE_LINE (
    invoice_no   CHAR(9)      NOT NULL,
    line_no      SMALLINT     NOT NULL,
    description  VARCHAR(60)  NOT NULL,
    line_amount  DECIMAL(8,2) NOT NULL,
    CONSTRAINT PK_INVOICE_LINE PRIMARY KEY (invoice_no, line_no),
    CONSTRAINT FK_LINE_INVOICE FOREIGN KEY (invoice_no) REFERENCES INVOICE (invoice_no)
        ON UPDATE CASCADE ON DELETE CASCADE,
    CONSTRAINT CK_LINE_NO      CHECK (line_no > 0),
    CONSTRAINT CK_LINE_AMOUNT  CHECK (line_amount > 0)
);

/* --------------------------------------------------------------------------
   PAYMENT  -  1:N from INVOICE ("each invoice has zero or more payments").
   -------------------------------------------------------------------------- */
CREATE TABLE PAYMENT (
    payment_id     CHAR(9)      NOT NULL,
    invoice_no     CHAR(9)      NOT NULL,
    paid_date      DATE         NOT NULL,
    amount_paid    DECIMAL(8,2) NOT NULL,
    payment_method VARCHAR(12)  NOT NULL,
    CONSTRAINT PK_PAYMENT      PRIMARY KEY (payment_id),
    CONSTRAINT FK_PAY_INVOICE  FOREIGN KEY (invoice_no) REFERENCES INVOICE (invoice_no)
        ON UPDATE CASCADE ON DELETE RESTRICT,
    CONSTRAINT CK_PAY_METHOD   CHECK (payment_method IN ('EFT','CARD','BPAY','CASH','CENTREPAY')),
    CONSTRAINT CK_PAY_AMOUNT   CHECK (amount_paid > 0)
);


/* ==========================================================================
   PART 2B - INDEXES
   --------------------------------------------------------------------------
   The Assignment 1 project plan committed to "keys and indexing on high
   traffic lookups (person, enrolment, invoice)". This block delivers that.

   TWO POINTS WORTH STATING IN THE PRESENTATION

   1. WHAT IS ALREADY INDEXED, AND WHY NOTHING BELOW DUPLICATES IT.
      SQLite creates an index automatically for every PRIMARY KEY and every
      UNIQUE constraint. Creating our own index on those columns would cost
      storage and slow every INSERT while buying nothing.
      A composite primary key is indexed on its columns IN ORDER, so its
      LEFTMOST column is already covered too. That is why, for example,
      GUARDIANSHIP.student_person_id gets no index (leftmost in the PK) but
      GUARDIANSHIP.guardian_person_id does (second in the PK, so a lookup by
      guardian alone cannot use the PK index).

   2. INDEXES ARE PHYSICAL, NOT LOGICAL.
      An index belongs to the internal (physical) level of the ANSI-SPARC
      architecture, not the conceptual level. It changes HOW FAST the DBMS
      finds rows; it never changes WHICH rows a query returns. Every query in
      Part 6 returns exactly the same result set with these indexes present or
      absent. This is data independence in practice: the physical storage
      strategy can be tuned without touching the conceptual schema, so the EER
      and UML models in our submission remain valid and unchanged.
   ========================================================================== */

/* ---- Foreign key columns not already covered by a PK or UNIQUE index ---- */
CREATE INDEX IX_STUDENT_ACCOUNT        ON STUDENT (account_no);
CREATE INDEX IX_STAFF_SUPERVISOR       ON STAFF (supervisor_person_id);
CREATE INDEX IX_GUARDIAN_ACCOUNT       ON GUARDIAN (account_no);
CREATE INDEX IX_GUARDIANSHIP_GUARDIAN  ON GUARDIANSHIP (guardian_person_id);
CREATE INDEX IX_PROGRAM_SUBJECT_SUBJ   ON PROGRAM_SUBJECT (subject_code);
CREATE INDEX IX_SUBJ_PREREQ_PRE        ON SUBJECT_PREREQUISITE (prerequisite_code);
CREATE INDEX IX_ENROLMENT_PROGRAM      ON ENROLMENT (program_code);
CREATE INDEX IX_ENROLMENT_CAMPUS       ON ENROLMENT (campus_code);
CREATE INDEX IX_OFFERING_CAMPUS        ON COURSE_OFFERING (campus_code);
CREATE INDEX IX_OFFERING_TERM          ON COURSE_OFFERING (term_code);
CREATE INDEX IX_OFFERING_STAFF         ON COURSE_OFFERING (lead_staff_id);
CREATE INDEX IX_HOST_EMPLOYER_ACCOUNT  ON HOST_EMPLOYER (account_no);
CREATE INDEX IX_PLACEMENT_EMPLOYER     ON PLACEMENT (employer_abn);
CREATE INDEX IX_PLACEMENT_AGREEMENT    ON PLACEMENT (agreement_id);
CREATE INDEX IX_INVOICE_ACCOUNT        ON INVOICE (account_no);
CREATE INDEX IX_INVOICE_STUDENT        ON INVOICE (student_person_id);
CREATE INDEX IX_INVOICE_TERM           ON INVOICE (term_code);
CREATE INDEX IX_PAYMENT_INVOICE        ON PAYMENT (invoice_no);

/* The composite foreign key from SUBJECT_ENROLMENT to COURSE_OFFERING is not
   the leftmost part of its primary key (student_person_id is), so a lookup
   of "everyone enrolled in this offering" cannot use the PK index. */
CREATE INDEX IX_SUBJECT_ENROLMENT_OFFERING
    ON SUBJECT_ENROLMENT (subject_code, campus_code, term_code);

/* ---- Columns the four query use cases filter or sort on ---------------- */

/* Use case 1 filters STAFF on blue_card_expiry and sorts by it. */
CREATE INDEX IX_STAFF_BLUE_CARD        ON STAFF (blue_card_expiry);

/* Use case 2 filters INVOICE on due_date AND invoice_status, then sorts by
   due_date. A composite index in that column order serves the filter and the
   sort with one structure. */
CREATE INDEX IX_INVOICE_DUE_STATUS     ON INVOICE (due_date, invoice_status);

/* Use case 3 filters ENROLMENT on enrolment_status, and use case 4 joins on
   student_person_id filtered by the same status. */
CREATE INDEX IX_ENROLMENT_STATUS       ON ENROLMENT (enrolment_status, student_person_id);

/* Use case 3 sorts by campus_name then family_name. */
CREATE INDEX IX_CAMPUS_NAME            ON CAMPUS (campus_name);
CREATE INDEX IX_PERSON_FAMILY_NAME     ON PERSON (family_name);

/* Use case 4 reads V_INVOICE_BALANCE, which aggregates lines and payments
   per invoice, then filters on a positive balance. */
CREATE INDEX IX_SUBJECT_ENROLMENT_STATUS ON SUBJECT_ENROLMENT (se_status);
CREATE INDEX IX_PLACEMENT_STUDENT_START  ON PLACEMENT (student_person_id, start_date);


/* ==========================================================================
   PART 3 - DML: INSERT STATEMENTS (SYNTHETIC SAMPLE DATA)
   --------------------------------------------------------------------------
   Parent tables are populated before child tables so that every foreign key
   resolves at the moment of insertion.
   ========================================================================== */

/* ---- Billing accounts (the categorization target) ---------------------- */
INSERT INTO BILLING_ACCOUNT (account_no, account_opened, account_status) VALUES
 ('ACC-1001','2025-11-03','ACTIVE'),
 ('ACC-1002','2025-11-03','ACTIVE'),
 ('ACC-1003','2025-11-17','ACTIVE'),
 ('ACC-1004','2026-01-12','ACTIVE'),
 ('ACC-1005','2026-01-12','ACTIVE'),
 ('ACC-1006','2026-02-02','ACTIVE'),
 ('ACC-1007','2026-02-02','SUSPENDED'),
 ('ACC-1008','2026-02-16','ACTIVE');

/* ---- People -----------------------------------------------------------
   P1001-P1010 are students, P1011-P1015 are staff, P1016-P1020 are
   guardians. P1005 appears in BOTH the STAFF and GUARDIAN subclasses,
   which is what makes the specialization OVERLAPPING rather than disjoint.
   ----------------------------------------------------------------------- */
INSERT INTO PERSON (person_id, given_name, family_name, date_of_birth, email,
                    street_address, suburb, state, postcode) VALUES
 ('P1001','Tahlia',  'Nguyen',    '2009-04-18','tahlia.nguyen@student.tis.qld.edu.au', '14 Rosewood Street','Eagle Farm','QLD','4009'),
 ('P1002','Jayden',  'Okafor',    '2008-11-02','jayden.okafor@student.tis.qld.edu.au', '2/71 Hamilton Road','Hendra',    'QLD','4011'),
 ('P1003','Mia',     'Fletcher',  '2009-01-27','mia.fletcher@student.tis.qld.edu.au',  '9 Bremer Court',    'Ipswich',   'QLD','4305'),
 ('P1004','Kai',     'Waitoa',    '2008-06-30','kai.waitoa@student.tis.qld.edu.au',    '188 Brisbane Road', 'Booval',    'QLD','4304'),
 ('P1005','Priya',   'Raman',     '1984-09-12','priya.raman@tis.qld.edu.au',           '33 Wynnum Road',    'Cleveland', 'QLD','4163'),
 ('P1006','Ethan',   'Brady',     '2009-08-05','ethan.brady@student.tis.qld.edu.au',   '5 Shore Street',    'Cleveland', 'QLD','4163'),
 ('P1007','Amara',   'Nkemelu',   '2008-03-14','amara.nkemelu@student.tis.qld.edu.au', '61 Middle Street',  'Cleveland', 'QLD','4163'),
 ('P1008','Lucas',   'Hartley',   '2007-12-09','lucas.hartley@student.tis.qld.edu.au', '12 Beams Road',     'Caboolture','QLD','4510'),
 ('P1009','Zara',    'Ahmadi',    '2009-05-21','zara.ahmadi@student.tis.qld.edu.au',   '77 King Street',    'Caboolture','QLD','4510'),
 ('P1010','Noah',    'Petrov',    '2008-02-11','noah.petrov@student.tis.qld.edu.au',   '4 Lomandra Drive',  'Morayfield','QLD','4506'),
 ('P1011','Grace',   'Whitlam',   '1979-07-23','grace.whitlam@tis.qld.edu.au',         '20 Kingsford Drive','Ascot',     'QLD','4007'),
 ('P1012','Daniel',  'Okonjo',    '1988-02-04','daniel.okonjo@tis.qld.edu.au',         '15 Limestone St',   'Ipswich',   'QLD','4305'),
 ('P1013','Sarah',   'McKenzie',  '1991-10-19','sarah.mckenzie@tis.qld.edu.au',        '8 Anzac Avenue',    'Redcliffe', 'QLD','4020'),
 ('P1014','Tom',     'Ellery',    '1975-01-30','tom.ellery@tis.qld.edu.au',            '3 Prospect Road',   'Newstead',  'QLD','4006'),
 ('P1015','Fatima',  'Al-Hassan', '1986-12-15','fatima.alhassan@tis.qld.edu.au',       '41 Morayfield Road','Morayfield','QLD','4506'),
 ('P1016','Linh',    'Nguyen',    '1982-03-08','linh.nguyen@example.com',              '14 Rosewood Street','Eagle Farm','QLD','4009'),
 ('P1017','Chidi',   'Okafor',    '1980-05-25','chidi.okafor@example.com',             '2/71 Hamilton Road','Hendra',    'QLD','4011'),
 ('P1018','Rebecca', 'Fletcher',  '1983-08-17','rebecca.fletcher@example.com',         '9 Bremer Court',    'Ipswich',   'QLD','4305'),
 ('P1019','Hemi',    'Waitoa',    '1981-11-11','hemi.waitoa@example.com',              '188 Brisbane Road', 'Booval',    'QLD','4304'),
 ('P1020','Marcus',  'Hartley',   '1978-04-02',NULL,                                   '12 Beams Road',     'Caboolture','QLD','4510');

/* ---- Multivalued attribute type: phone numbers ------------------------- */
INSERT INTO PERSON_PHONE (person_id, phone_number, phone_type) VALUES
 ('P1001','0412 883 001','MOBILE'),
 ('P1001','07 3268 1140','HOME'),
 ('P1002','0431 552 118','MOBILE'),
 ('P1005','0499 210 774','MOBILE'),
 ('P1005','07 3821 6600','WORK'),
 ('P1008','0455 907 233','MOBILE'),
 ('P1011','07 3630 9000','WORK'),
 ('P1012','0417 664 902','MOBILE'),
 ('P1016','0402 776 318','MOBILE'),
 ('P1016','07 3268 1140','HOME'),
 ('P1017','0438 119 620','MOBILE'),
 ('P1020','0466 340 815','MOBILE');

/* ---- STUDENT subclass -------------------------------------------------- */
/* Only ADULT students hold their own billing account. For students who are
   minors the account is held by a guardian, and one account is held by a
   sponsoring employer. Each account therefore has exactly ONE holder, which
   is what the union symbol in the EER categorization asserts. */
INSERT INTO STUDENT (person_id, student_no, usi, year_level, commenced_date, account_no) VALUES
 ('P1001','S2026001','U8H4K2M9Q1',11,'2026-01-28',NULL),
 ('P1002','S2026002','U3P7R5T2W8',12,'2026-01-28',NULL),
 ('P1003','S2026003','U6J9L4N7B3',11,'2026-01-28',NULL),
 ('P1004','S2026004','U2K8M3Q6X5',12,'2026-01-28',NULL),
 ('P1006','S2026005','U9V4Z7C1D6',10,'2026-01-28',NULL),
 ('P1007','S2026006','U5G2H8J4K7',12,'2026-01-28','ACC-1006'),
 ('P1008','S2026007','U1N6P3R9S2',12,'2026-01-28',NULL),
 ('P1009','S2026008','U7T4W1Y8Z5',11,'2026-01-28',NULL),
 ('P1010','S2026009',NULL,          12,'2026-04-20',NULL),
 ('P1005','S2026010','U4B9D2F6G3',12,'2026-01-28',NULL);

/* ---- STAFF subclass ---------------------------------------------------- */
INSERT INTO STAFF (person_id, staff_no, position_title, employment_type, blue_card_expiry, supervisor_person_id) VALUES
 ('P1011','E100001','Principal',                    'Full-time','2028-03-31', NULL),
 ('P1014','E100002','Head of Vocational Education', 'Full-time','2027-06-30','P1011'),
 ('P1012','E100003','VET Trainer and Assessor',     'Full-time','2026-10-15','P1014'),
 ('P1013','E100004','Senior Trainer',               'Part-time','2026-11-28','P1014'),
 ('P1015','E100005','Trainer and Assessor',         'Casual',   '2026-09-30','P1014'),
 ('P1005','E100006','Workplace Learning Coordinator','Part-time','2027-02-14','P1011');

/* ---- GUARDIAN subclass. P1005 is ALSO staff: the OVERLAP case. --------- */
INSERT INTO GUARDIAN (person_id, preferred_contact, account_no) VALUES
 ('P1016','EMAIL','ACC-1001'),
 ('P1017','SMS',  'ACC-1002'),
 ('P1018','EMAIL','ACC-1003'),
 ('P1019','PHONE','ACC-1004'),
 ('P1020','POST', 'ACC-1007'),
 ('P1005','EMAIL','ACC-1005');

INSERT INTO GUARDIANSHIP (student_person_id, guardian_person_id, relationship_type, is_primary_contact) VALUES
 ('P1001','P1016','Mother',     'Y'),
 ('P1002','P1017','Father',     'Y'),
 ('P1003','P1018','Mother',     'Y'),
 ('P1004','P1019','Father',     'Y'),
 ('P1006','P1005','Mother',     'Y'),
 ('P1008','P1020','Father',     'Y'),
 ('P1009','P1018','Aunt',       'N'),
 ('P1007','P1019','Grandfather','Y');

/* ---- Campuses, programs, terms ----------------------------------------- */
INSERT INTO CAMPUS (campus_code, campus_name, suburb, state, postcode, opened_date) VALUES
 ('EGLF','Eagle Farm Campus', 'Eagle Farm','QLD','4009','2018-01-15'),
 ('IPSW','Ipswich Campus',    'Ipswich',   'QLD','4305','2019-01-14'),
 ('RDLD','Redlands Campus',   'Cleveland', 'QLD','4163','2021-01-18'),
 ('CABO','Caboolture Campus', 'Caboolture','QLD','4510','2023-01-16'),
 ('TWMB','Toowoomba Campus',  'Toowoomba', 'QLD','4350','2026-01-19');

INSERT INTO PROGRAM (program_code, program_name, aqf_level, duration_terms) VALUES
 ('PRG101','Certificate II in Construction Pathways',      2, 6),
 ('PRG102','Certificate III in Business',                  3, 8),
 ('PRG103','Certificate II in Engineering Pathways',       2, 6),
 ('PRG104','Certificate III in Early Childhood Education', 3, 8);

INSERT INTO TERM (term_code, academic_year, term_number, start_date, end_date) VALUES
 ('2026T1',2026,1,'2026-01-28','2026-04-02'),
 ('2026T2',2026,2,'2026-04-20','2026-06-26'),
 ('2026T3',2026,3,'2026-07-13','2026-09-18'),
 ('2026T4',2026,4,'2026-10-06','2026-12-11');

/* ---- Subjects and the total, disjoint specialization ------------------- */
INSERT INTO SUBJECT (subject_code, subject_title, nominal_hours, subject_kind) VALUES
 ('SUB-0001','Essential English',                       55,'QCAA'),
 ('SUB-0002','Essential Mathematics',                   55,'QCAA'),
 ('SUB-0003','Science in Practice',                     55,'QCAA'),
 ('SUB-0004','Industry Placement Studies',              40,'QCAA'),
 ('SUB-0005','Work Safely in the Construction Industry',20,'VET'),
 ('SUB-0006','Use Business Software Applications',      60,'VET'),
 ('SUB-0007','Apply Basic Engineering Principles',      80,'VET'),
 ('SUB-0008','Provide Care for Children',               70,'VET');

INSERT INTO QCAA_SUBJECT (subject_code, syllabus_year, subject_category) VALUES
 ('SUB-0001',2025,'Applied'),
 ('SUB-0002',2025,'Applied'),
 ('SUB-0003',2025,'Applied'),
 ('SUB-0004',2024,'Short');

INSERT INTO VET_UNIT (subject_code, uoc_code, training_package_code) VALUES
 ('SUB-0005','CPCWHS1001','CPC'),
 ('SUB-0006','BSBTEC301', 'BSB'),
 ('SUB-0007','MEM13015',  'MEM'),
 ('SUB-0008','CHCECE056', 'CHC');

INSERT INTO PROGRAM_SUBJECT (program_code, subject_code, is_core, sequence_no) VALUES
 ('PRG101','SUB-0001','Y',1),
 ('PRG101','SUB-0002','Y',2),
 ('PRG101','SUB-0005','Y',3),
 ('PRG101','SUB-0004','N',4),
 ('PRG102','SUB-0001','Y',1),
 ('PRG102','SUB-0006','Y',2),
 ('PRG102','SUB-0004','N',3),
 ('PRG103','SUB-0002','Y',1),
 ('PRG103','SUB-0003','Y',2),
 ('PRG103','SUB-0007','Y',3),
 ('PRG104','SUB-0001','Y',1),
 ('PRG104','SUB-0008','Y',2);

/* ---- Unary M:N relationship type: subject prerequisites ---------------- */
INSERT INTO SUBJECT_PREREQUISITE (subject_code, prerequisite_code) VALUES
 ('SUB-0007','SUB-0002'),
 ('SUB-0004','SUB-0005'),
 ('SUB-0008','SUB-0001');

/* ---- Program enrolments ------------------------------------------------ */
INSERT INTO ENROLMENT (student_person_id, program_code, campus_code, enrolment_date, enrolment_status) VALUES
 ('P1001','PRG102','EGLF','2026-01-28','ACTIVE'),
 ('P1002','PRG101','EGLF','2026-01-28','ACTIVE'),
 ('P1003','PRG104','IPSW','2026-01-28','ACTIVE'),
 ('P1004','PRG101','IPSW','2026-01-28','ACTIVE'),
 ('P1006','PRG103','RDLD','2026-01-28','ACTIVE'),
 ('P1007','PRG102','RDLD','2026-01-28','ACTIVE'),
 ('P1008','PRG101','CABO','2026-01-28','ACTIVE'),
 ('P1009','PRG104','CABO','2026-01-28','ACTIVE'),
 ('P1010','PRG103','CABO','2026-04-20','ACTIVE'),
 ('P1005','PRG102','RDLD','2026-01-28','COMPLETED'),
 ('P1002','PRG102','EGLF','2026-04-20','DEFERRED');

/* ---- The aggregated ternary: course offerings -------------------------- */
INSERT INTO COURSE_OFFERING (subject_code, campus_code, term_code, lead_staff_id, delivery_mode, max_capacity) VALUES
 ('SUB-0001','EGLF','2026T1','P1013','ON_CAMPUS',24),
 ('SUB-0001','IPSW','2026T1','P1012','ON_CAMPUS',22),
 ('SUB-0001','RDLD','2026T2','P1013','ONLINE',   20),
 ('SUB-0002','EGLF','2026T1','P1015','ON_CAMPUS',24),
 ('SUB-0002','IPSW','2026T2','P1012','ON_CAMPUS',20),
 ('SUB-0002','CABO','2026T2','P1015','ON_CAMPUS',18),
 ('SUB-0003','RDLD','2026T2','P1015','ON_CAMPUS',18),
 ('SUB-0005','EGLF','2026T2','P1012','WORKPLACE',16),
 ('SUB-0005','IPSW','2026T2','P1012','WORKPLACE',16),
 ('SUB-0005','CABO','2026T3','P1015','WORKPLACE',15),
 ('SUB-0006','EGLF','2026T2','P1013','ON_CAMPUS',24),
 ('SUB-0006','RDLD','2026T3','P1013','ONLINE',   20),
 ('SUB-0007','RDLD','2026T3','P1014','ON_CAMPUS',14),
 ('SUB-0008','IPSW','2026T2','P1005','ON_CAMPUS',18),
 ('SUB-0008','CABO','2026T3','P1005','ON_CAMPUS',16),
 ('SUB-0004','EGLF','2026T3','P1005','WORKPLACE',20);

/* ---- Subject enrolments ------------------------------------------------ */
INSERT INTO SUBJECT_ENROLMENT (student_person_id, subject_code, campus_code, term_code, enrolled_on, se_status) VALUES
 ('P1001','SUB-0001','EGLF','2026T1','2026-01-29','COMPLETED'),
 ('P1001','SUB-0006','EGLF','2026T2','2026-04-21','COMPLETED'),
 ('P1001','SUB-0004','EGLF','2026T3','2026-07-14','ENROLLED'),
 ('P1002','SUB-0001','EGLF','2026T1','2026-01-29','COMPLETED'),
 ('P1002','SUB-0002','EGLF','2026T1','2026-01-29','COMPLETED'),
 ('P1002','SUB-0005','EGLF','2026T2','2026-04-21','COMPLETED'),
 ('P1003','SUB-0001','IPSW','2026T1','2026-01-29','COMPLETED'),
 ('P1003','SUB-0008','IPSW','2026T2','2026-04-21','COMPLETED'),
 ('P1004','SUB-0001','IPSW','2026T1','2026-01-29','COMPLETED'),
 ('P1004','SUB-0002','IPSW','2026T2','2026-04-21','WITHDRAWN'),
 ('P1004','SUB-0005','IPSW','2026T2','2026-04-21','COMPLETED'),
 ('P1006','SUB-0001','RDLD','2026T2','2026-04-21','COMPLETED'),
 ('P1006','SUB-0003','RDLD','2026T2','2026-04-21','COMPLETED'),
 ('P1006','SUB-0007','RDLD','2026T3','2026-07-14','ENROLLED'),
 ('P1007','SUB-0001','RDLD','2026T2','2026-04-21','COMPLETED'),
 ('P1007','SUB-0006','RDLD','2026T3','2026-07-14','ENROLLED'),
 ('P1008','SUB-0002','CABO','2026T2','2026-04-21','COMPLETED'),
 ('P1008','SUB-0005','CABO','2026T3','2026-07-14','ENROLLED'),
 ('P1009','SUB-0002','CABO','2026T2','2026-04-21','COMPLETED'),
 ('P1009','SUB-0008','CABO','2026T3','2026-07-14','ENROLLED'),
 ('P1010','SUB-0002','CABO','2026T2','2026-04-21','COMPLETED'),
 ('P1005','SUB-0001','RDLD','2026T2','2026-04-21','COMPLETED');

/* ---- Results (1:1 with subject enrolment; only completed ones) --------- */
INSERT INTO RESULT (student_person_id, subject_code, campus_code, term_code,
                    result_type, grade_letter, competency_outcome, awarded_date) VALUES
 ('P1001','SUB-0001','EGLF','2026T1','GRADE',     'B', NULL, '2026-04-08'),
 ('P1001','SUB-0006','EGLF','2026T2','COMPETENCY',NULL,'C',  '2026-07-02'),
 ('P1002','SUB-0001','EGLF','2026T1','GRADE',     'C', NULL, '2026-04-08'),
 ('P1002','SUB-0002','EGLF','2026T1','GRADE',     'D', NULL, '2026-04-08'),
 ('P1002','SUB-0005','EGLF','2026T2','COMPETENCY',NULL,'C',  '2026-07-02'),
 ('P1003','SUB-0001','IPSW','2026T1','GRADE',     'A', NULL, '2026-04-08'),
 ('P1003','SUB-0008','IPSW','2026T2','COMPETENCY',NULL,'C',  '2026-07-02'),
 ('P1004','SUB-0001','IPSW','2026T1','GRADE',     'C', NULL, '2026-04-08'),
 ('P1004','SUB-0005','IPSW','2026T2','COMPETENCY',NULL,'NYC','2026-07-02'),
 ('P1006','SUB-0001','RDLD','2026T2','GRADE',     'B', NULL, '2026-07-02'),
 ('P1006','SUB-0003','RDLD','2026T2','GRADE',     'B', NULL, '2026-07-02'),
 ('P1007','SUB-0001','RDLD','2026T2','GRADE',     'A', NULL, '2026-07-02'),
 ('P1008','SUB-0002','CABO','2026T2','GRADE',     'E', NULL, '2026-07-02'),
 ('P1009','SUB-0002','CABO','2026T2','GRADE',     'C', NULL, '2026-07-02'),
 ('P1010','SUB-0002','CABO','2026T2','GRADE',     'D', NULL, '2026-07-02'),
 ('P1005','SUB-0001','RDLD','2026T2','GRADE',     'A', NULL, '2026-07-02');

/* ---- Qualification awarded on a completed enrolment -------------------- */
INSERT INTO QUALIFICATION (qualification_id, student_person_id, program_code,
                           qualification_name, certificate_no, awarded_date) VALUES
 ('QUAL0001','P1005','PRG102','Certificate III in Business','BSB30120-2026-0417','2026-07-10');

/* ---- Host employers ---------------------------------------------------- */
INSERT INTO HOST_EMPLOYER (employer_abn, employer_name, industry_sector, contact_email, account_no) VALUES
 ('51824753556','Brisbane Build Co',        'Construction',             'wpl@brisbanebuild.example.com',   NULL),
 ('74629381045','Moreton Bay Childcare',    'Education and Training',   'admin@mbchildcare.example.com',   NULL),
 ('33590127864','Ipswich Precision Metals', 'Manufacturing',            'hr@ipswichmetals.example.com',    'ACC-1008'),
 ('62018475930','Redlands Office Solutions','Professional Services',    'careers@redlandsoffice.example.com', NULL),
 ('88402917365','Northside Logistics Group','Transport and Warehousing', NULL,                             NULL);

/* ---- Placement agreements (the entity attached to the aggregation) ----- */
INSERT INTO PLACEMENT_AGREEMENT (agreement_id, signed_date, expiry_date, insurance_policy_no) VALUES
 ('AGR-0001','2026-04-14','2026-12-18','WPL-QLD-2026-0041'),
 ('AGR-0002','2026-04-14','2026-12-18','WPL-QLD-2026-0042'),
 ('AGR-0003','2026-07-06','2027-06-30','WPL-QLD-2026-0043'),
 ('AGR-0004','2026-07-06','2027-06-30','WPL-QLD-2026-0044'),
 ('AGR-0005','2026-02-10','2026-12-18','WPL-QLD-2026-0018');

/* ---- Placements (the aggregated participation) ------------------------- */
INSERT INTO PLACEMENT (student_person_id, employer_abn, start_date, end_date, hours_per_week, agreement_id) VALUES
 ('P1002','51824753556','2026-04-27','2026-06-26',16,'AGR-0001'),
 ('P1004','51824753556','2026-04-27','2026-06-26',16,'AGR-0002'),
 ('P1003','74629381045','2026-07-20',NULL,          14,'AGR-0003'),
 ('P1009','74629381045','2026-07-20',NULL,          14,'AGR-0004'),
 ('P1005','62018475930','2026-02-17','2026-06-26',12,'AGR-0005');

/* ---- Invoices, lines and payments -------------------------------------- */
INSERT INTO INVOICE (invoice_no, account_no, student_person_id, term_code, issue_date, due_date, invoice_status) VALUES
 ('INV-26001','ACC-1001','P1001','2026T1','2026-02-02','2026-02-23','PAID'),
 ('INV-26002','ACC-1002','P1002','2026T1','2026-02-02','2026-02-23','PAID'),
 ('INV-26003','ACC-1003','P1003','2026T1','2026-02-02','2026-02-23','PART_PAID'),
 ('INV-26004','ACC-1004','P1004','2026T1','2026-02-02','2026-02-23','PAID'),
 ('INV-26005','ACC-1005','P1006','2026T1','2026-02-02','2026-02-23','PAID'),
 ('INV-26006','ACC-1006','P1007','2026T1','2026-02-02','2026-02-23','PART_PAID'),
 ('INV-26007','ACC-1007','P1008','2026T1','2026-02-02','2026-02-23','ISSUED'),
 ('INV-26008','ACC-1008','P1009','2026T1','2026-02-02','2026-02-23','PAID'),
 ('INV-26009','ACC-1001','P1001','2026T2','2026-04-24','2026-05-15','PAID'),
 ('INV-26010','ACC-1002','P1002','2026T2','2026-04-24','2026-05-15','PART_PAID'),
 ('INV-26011','ACC-1003','P1003','2026T2','2026-04-24','2026-05-15','ISSUED'),
 ('INV-26012','ACC-1007','P1008','2026T2','2026-04-24','2026-05-15','ISSUED'),
 ('INV-26013','ACC-1006','P1007','2026T3','2026-07-17','2026-08-07','ISSUED'),
 ('INV-26014','ACC-1008','P1009','2026T3','2026-07-17','2026-08-07','PART_PAID');

INSERT INTO INVOICE_LINE (invoice_no, line_no, description, line_amount) VALUES
 ('INV-26001',1,'Term 1 tuition contribution',           680.00),
 ('INV-26001',2,'Student resource levy',                 145.00),
 ('INV-26002',1,'Term 1 tuition contribution',           680.00),
 ('INV-26002',2,'Construction PPE kit',                  210.00),
 ('INV-26003',1,'Term 1 tuition contribution',           680.00),
 ('INV-26003',2,'Student resource levy',                 145.00),
 ('INV-26003',3,'Early childhood placement uniform',     185.00),
 ('INV-26004',1,'Term 1 tuition contribution',           680.00),
 ('INV-26005',1,'Term 1 tuition contribution',           680.00),
 ('INV-26005',2,'Student resource levy',                 145.00),
 ('INV-26006',1,'Term 1 tuition contribution',           680.00),
 ('INV-26006',2,'Business software licence',              95.00),
 ('INV-26007',1,'Term 1 tuition contribution',           680.00),
 ('INV-26007',2,'Student resource levy',                 145.00),
 ('INV-26007',3,'Construction white card assessment',    120.00),
 ('INV-26008',1,'Term 1 tuition contribution',           680.00),
 ('INV-26009',1,'Term 2 tuition contribution',           680.00),
 ('INV-26010',1,'Term 2 tuition contribution',           680.00),
 ('INV-26010',2,'Workplace placement travel subsidy',     90.00),
 ('INV-26011',1,'Term 2 tuition contribution',           680.00),
 ('INV-26011',2,'Student resource levy',                 145.00),
 ('INV-26012',1,'Term 2 tuition contribution',           680.00),
 ('INV-26012',2,'Overdue account administration fee',     55.00),
 ('INV-26013',1,'Term 3 tuition contribution',           680.00),
 ('INV-26014',1,'Term 3 tuition contribution',           680.00),
 ('INV-26014',2,'Engineering workshop consumables',      130.00);

INSERT INTO PAYMENT (payment_id, invoice_no, paid_date, amount_paid, payment_method) VALUES
 ('PAY-26001','INV-26001','2026-02-11', 825.00,'EFT'),
 ('PAY-26002','INV-26002','2026-02-14', 890.00,'CARD'),
 ('PAY-26003','INV-26003','2026-02-20', 500.00,'BPAY'),
 ('PAY-26004','INV-26004','2026-02-09', 680.00,'EFT'),
 ('PAY-26005','INV-26005','2026-02-18', 825.00,'CARD'),
 ('PAY-26006','INV-26006','2026-02-21', 400.00,'CENTREPAY'),
 ('PAY-26007','INV-26008','2026-02-12', 680.00,'EFT'),
 ('PAY-26008','INV-26009','2026-05-04', 680.00,'EFT'),
 ('PAY-26009','INV-26010','2026-05-12', 300.00,'CENTREPAY'),
 ('PAY-26010','INV-26010','2026-06-02', 200.00,'CENTREPAY'),
 ('PAY-26011','INV-26014','2026-08-01', 400.00,'CARD');


/* ==========================================================================
   PART 3B - ADDITIONAL SAMPLE DATA
   --------------------------------------------------------------------------
   Scales the dataset to a size that makes the aggregate queries in Part 6
   meaningful: 42 people, 24 students, 10 staff, 32 course offerings,
   95 subject enrolments, 71 results, 42 invoices.

   Nothing above this line is modified. Every row here is new, and the
   deliberate edge cases from the original dataset are preserved and extended:
     - people holding more than one role (P1005, and now P1035)
     - students with no workplace placement recorded
     - subject enrolments that are enrolled but not yet assessed
     - part-paid and unpaid invoices
     - a student with no billing account and no invoices (P1010)
     - a campus that was dormant and now has students (Toowoomba)

   Parent rows precede child rows, so every foreign key resolves on insertion.
   All data remains synthetic.
   ========================================================================== */

/* ---- Billing accounts -------------------------------------------------- */
INSERT INTO BILLING_ACCOUNT (account_no, account_opened, account_status) VALUES
 ('ACC-1009','2026-01-19','ACTIVE'),
 ('ACC-1010','2026-01-19','ACTIVE'),
 ('ACC-1011','2026-01-19','ACTIVE'),
 ('ACC-1012','2026-01-20','ACTIVE'),
 ('ACC-1013','2026-01-20','ACTIVE'),
 ('ACC-1014','2026-01-20','ACTIVE'),
 ('ACC-1015','2026-01-21','ACTIVE'),
 ('ACC-1016','2026-01-21','ACTIVE'),
 ('ACC-1017','2026-01-21','ACTIVE'),
 ('ACC-1018','2026-01-22','ACTIVE'),
 ('ACC-1019','2026-01-22','SUSPENDED'),
 ('ACC-1020','2026-01-22','ACTIVE'),
 ('ACC-1021','2026-01-23','ACTIVE'),
 ('ACC-1022','2026-01-23','ACTIVE');

/* ---- People: 14 students, 4 staff, 4 guardians -------------------------
   P1035 is inserted into BOTH the STAFF and GUARDIAN subclasses, giving a
   second instance of the overlapping specialization alongside P1005.
   ----------------------------------------------------------------------- */
INSERT INTO PERSON (person_id, given_name, family_name, date_of_birth, email,
                    street_address, suburb, state, postcode) VALUES
 ('P1021','Sienna', 'Marsh',      '2007-09-14','sienna.marsh@student.tis.qld.edu.au',   '18 Nudgee Road',      'Hendra',     'QLD','4011'),
 ('P1022','Bilal',  'Haddad',     '2007-11-30','bilal.haddad@student.tis.qld.edu.au',   '7 Schneider Road',    'Eagle Farm', 'QLD','4009'),
 ('P1023','Ruby',   'Tanaka',     '2008-01-22','ruby.tanaka@student.tis.qld.edu.au',    '52 Racecourse Road',  'Ascot',      'QLD','4007'),
 ('P1024','Oscar',  'Delaney',    '2007-06-08','oscar.delaney@student.tis.qld.edu.au',  '31 Warwick Road',     'Ipswich',    'QLD','4305'),
 ('P1025','Layla',  'Osman',      '2008-04-17','layla.osman@student.tis.qld.edu.au',    '104 Blackstone Road', 'Silkstone',  'QLD','4304'),
 ('P1026','Hunter', 'Kelly',      '2007-10-03','hunter.kelly@student.tis.qld.edu.au',   '6 Chermside Road',    'East Ipswich','QLD','4305'),
 ('P1027','Isla',   'Moreau',     '2008-02-26','isla.moreau@student.tis.qld.edu.au',    '22 Passage Street',   'Cleveland',  'QLD','4163'),
 ('P1028','Diego',  'Salazar',    '2009-07-19','diego.salazar@student.tis.qld.edu.au',  '9 Bloomfield Street', 'Cleveland',  'QLD','4163'),
 ('P1029','Freya',  'Lindqvist',  '2009-03-05','freya.lindqvist@student.tis.qld.edu.au','47 Queen Street',     'Cleveland',  'QLD','4163'),
 ('P1030','Malik',  'Traore',     '2009-11-12','malik.traore@student.tis.qld.edu.au',   '15 Hasking Street',   'Caboolture', 'QLD','4510'),
 ('P1031','Chloe',  'Barrett',    '2009-09-28','chloe.barrett@student.tis.qld.edu.au',  '88 Morayfield Road',  'Caboolture', 'QLD','4510'),
 ('P1032','Aarav',  'Chandra',    '2009-05-08','aarav.chandra@student.tis.qld.edu.au',  '3 Lear Street',       'Morayfield', 'QLD','4506'),
 ('P1033','Willow', 'Reid',       '2007-12-21','willow.reid@student.tis.qld.edu.au',    '12 Ruthven Street',   'Toowoomba',  'QLD','4350'),
 ('P1034','Samuel', 'Otieno',     '2008-08-16','samuel.otieno@student.tis.qld.edu.au',  '64 Herries Street',   'Toowoomba',  'QLD','4350'),
 ('P1035','Meena',  'Chandra',    '1985-06-11','meena.chandra@tis.qld.edu.au',          '3 Lear Street',       'Morayfield', 'QLD','4506'),
 ('P1036','Angus',  'Fraser',     '1977-02-19','angus.fraser@tis.qld.edu.au',           '29 Margaret Street',  'Toowoomba',  'QLD','4350'),
 ('P1037','Nadia',  'Petrosyan',  '1990-08-30','nadia.petrosyan@tis.qld.edu.au',        '11 Hume Street',      'Newstead',   'QLD','4006'),
 ('P1038','Beau',   'Larsen',     '1993-01-07','beau.larsen@tis.qld.edu.au',            '5 Bribie Street',     'Caboolture', 'QLD','4510'),
 ('P1039','Rosa',   'Salazar',    '1984-10-25','rosa.salazar@example.com',              '9 Bloomfield Street', 'Cleveland',  'QLD','4163'),
 ('P1040','Erik',   'Lindqvist',  '1979-12-03','erik.lindqvist@example.com',            '47 Queen Street',     'Cleveland',  'QLD','4163'),
 ('P1041','Aisha',  'Traore',     '1986-07-14','aisha.traore@example.com',              '15 Hasking Street',   'Caboolture', 'QLD','4510'),
 ('P1042','Neil',   'Barrett',    '1981-05-09',NULL,                                    '88 Morayfield Road',  'Caboolture', 'QLD','4510');

INSERT INTO PERSON_PHONE (person_id, phone_number, phone_type) VALUES
 ('P1021','0413 227 508','MOBILE'),
 ('P1024','0426 118 340','MOBILE'),
 ('P1027','0448 903 217','MOBILE'),
 ('P1028','0491 550 862','MOBILE'),
 ('P1030','0407 336 194','MOBILE'),
 ('P1033','0450 812 776','MOBILE'),
 ('P1035','0428 604 913','MOBILE'),
 ('P1035','07 5495 2200','WORK'),
 ('P1036','07 4638 7100','WORK'),
 ('P1037','0466 271 508','MOBILE'),
 ('P1039','0433 918 205','MOBILE'),
 ('P1039','07 3286 4471','HOME'),
 ('P1040','0419 774 630','MOBILE'),
 ('P1041','0475 208 361','MOBILE'),
 ('P1042','0402 663 907','MOBILE');

/* ---- Students. Adults hold their own account; minors are billed through a
        guardian or a sponsoring employer, so their account_no is NULL. ---- */
INSERT INTO STUDENT (person_id, student_no, usi, year_level, commenced_date, account_no) VALUES
 ('P1021','S2026011','U2M7X4B9K6',12,'2026-01-28','ACC-1009'),
 ('P1022','S2026012','U8Q3F6H1N4',12,'2026-01-28','ACC-1010'),
 ('P1023','S2026013','U5W9T2R7L3',12,'2026-01-28','ACC-1011'),
 ('P1024','S2026014','U1Z6C8V4P9',12,'2026-01-28','ACC-1012'),
 ('P1025','S2026015','U7D2G5J8M1',12,'2026-01-28','ACC-1013'),
 ('P1026','S2026016','U4K9N3Q6S8',12,'2026-01-28','ACC-1014'),
 ('P1027','S2026017','U9R5Y1B7E2',12,'2026-01-28','ACC-1015'),
 ('P1028','S2026018','U3H8L4W6Z1',11,'2026-01-28',NULL),
 ('P1029','S2026019','U6T1P9D3F5',11,'2026-01-28',NULL),
 ('P1030','S2026020','U2V7K4M8C6',10,'2026-01-28',NULL),
 ('P1031','S2026021','U8N5J2G9R3',11,'2026-01-28',NULL),
 ('P1032','S2026022','U1B6S3X7Q4',11,'2026-01-28',NULL),
 ('P1033','S2026023','U5F9M2H6T8',12,'2026-01-28',NULL),
 ('P1034','S2026024','U7L3W8N1V5',12,'2026-01-28',NULL);

/* ---- Staff. Note the Blue Card expiry dates: two of these four fall in the
        second half of 2026 and will therefore appear in query use case 1. -- */
INSERT INTO STAFF (person_id, staff_no, position_title, employment_type, blue_card_expiry, supervisor_person_id) VALUES
 ('P1035','E100007','Trainer and Assessor', 'Full-time','2026-09-30','P1014'),
 ('P1036','E100008','Campus Coordinator',   'Full-time','2027-05-31','P1011'),
 ('P1037','E100009','Senior Trainer',       'Part-time','2026-12-05','P1014'),
 ('P1038','E100010','Trainer and Assessor', 'Casual',   '2028-01-31','P1014');

/* ---- Guardians. P1035 appears here as well as in STAFF above. ---------- */
INSERT INTO GUARDIAN (person_id, preferred_contact, account_no) VALUES
 ('P1039','EMAIL','ACC-1016'),
 ('P1040','SMS',  'ACC-1017'),
 ('P1041','EMAIL','ACC-1018'),
 ('P1042','PHONE','ACC-1019'),
 ('P1035','EMAIL','ACC-1020');

INSERT INTO GUARDIANSHIP (student_person_id, guardian_person_id, relationship_type, is_primary_contact) VALUES
 ('P1028','P1039','Mother',     'Y'),
 ('P1029','P1040','Father',     'Y'),
 ('P1030','P1041','Mother',     'Y'),
 ('P1031','P1042','Father',     'Y'),
 ('P1032','P1035','Mother',     'Y'),
 ('P1023','P1016','Aunt',       'N'),
 ('P1025','P1018','Stepmother', 'N'),
 ('P1031','P1041','Aunt',       'N');

/* ---- Additional host employers, two of them sponsoring tuition --------- */
INSERT INTO HOST_EMPLOYER (employer_abn, employer_name, industry_sector, contact_email, account_no) VALUES
 ('29471058263','Moreton Trade Services',  'Construction',                    'wpl@moretontrade.example.com',   'ACC-1021'),
 ('55308914726','Toowoomba AgriTech',      'Agriculture',                     'people@twagritech.example.com',  'ACC-1022'),
 ('41726395084','Bayside Community Care',  'Health Care and Social Assistance',NULL,                            NULL);

/* ---- Program enrolments ------------------------------------------------ */
INSERT INTO ENROLMENT (student_person_id, program_code, campus_code, enrolment_date, enrolment_status) VALUES
 ('P1021','PRG102','EGLF','2026-01-28','ACTIVE'),
 ('P1022','PRG101','EGLF','2026-01-28','ACTIVE'),
 ('P1023','PRG102','EGLF','2026-01-28','ACTIVE'),
 ('P1024','PRG104','IPSW','2026-01-28','ACTIVE'),
 ('P1025','PRG101','IPSW','2026-01-28','ACTIVE'),
 ('P1026','PRG103','IPSW','2026-01-28','ACTIVE'),
 ('P1027','PRG102','RDLD','2026-01-28','ACTIVE'),
 ('P1028','PRG103','RDLD','2026-01-28','ACTIVE'),
 ('P1029','PRG104','RDLD','2026-01-28','ACTIVE'),
 ('P1030','PRG101','CABO','2026-01-28','ACTIVE'),
 ('P1031','PRG102','CABO','2026-01-28','ACTIVE'),
 ('P1032','PRG103','CABO','2026-01-28','ACTIVE'),
 ('P1033','PRG101','TWMB','2026-01-28','ACTIVE'),
 ('P1034','PRG104','TWMB','2026-01-28','ACTIVE'),
 ('P1024','PRG102','IPSW','2026-04-20','WITHDRAWN');

/* ---- Additional course offerings, including the first offerings ever run
        at the Toowoomba campus. Campus code CABO is used here because the
        re-code to CBLT happens later, in Part 4. ------------------------- */
INSERT INTO COURSE_OFFERING (subject_code, campus_code, term_code, lead_staff_id, delivery_mode, max_capacity) VALUES
 ('SUB-0001','CABO','2026T1','P1015','ON_CAMPUS',20),
 ('SUB-0001','TWMB','2026T1','P1036','ON_CAMPUS',18),
 ('SUB-0001','EGLF','2026T3','P1037','ON_CAMPUS',24),
 ('SUB-0002','RDLD','2026T1','P1013','ON_CAMPUS',22),
 ('SUB-0002','TWMB','2026T2','P1036','ON_CAMPUS',18),
 ('SUB-0003','EGLF','2026T3','P1015','ON_CAMPUS',20),
 ('SUB-0003','IPSW','2026T3','P1012','ON_CAMPUS',20),
 ('SUB-0004','IPSW','2026T3','P1005','WORKPLACE',18),
 ('SUB-0004','RDLD','2026T3','P1005','WORKPLACE',18),
 ('SUB-0004','CABO','2026T4','P1035','WORKPLACE',16),
 ('SUB-0005','RDLD','2026T3','P1038','WORKPLACE',16),
 ('SUB-0005','TWMB','2026T3','P1038','WORKPLACE',14),
 ('SUB-0006','IPSW','2026T3','P1037','ON_CAMPUS',22),
 ('SUB-0006','CABO','2026T4','P1013','ONLINE',   20),
 ('SUB-0007','EGLF','2026T4','P1014','ON_CAMPUS',14),
 ('SUB-0008','RDLD','2026T4','P1035','ON_CAMPUS',18);

/* ---- Subject enrolments for the new students -------------------------- */
INSERT INTO SUBJECT_ENROLMENT (student_person_id, subject_code, campus_code, term_code, enrolled_on, se_status) VALUES
 ('P1021','SUB-0001','EGLF','2026T1','2026-01-29','COMPLETED'),
 ('P1021','SUB-0002','EGLF','2026T1','2026-01-29','COMPLETED'),
 ('P1021','SUB-0006','EGLF','2026T2','2026-04-21','COMPLETED'),
 ('P1021','SUB-0003','EGLF','2026T3','2026-07-14','COMPLETED'),
 ('P1021','SUB-0004','EGLF','2026T3','2026-07-14','ENROLLED'),
 ('P1022','SUB-0001','EGLF','2026T1','2026-01-29','COMPLETED'),
 ('P1022','SUB-0002','EGLF','2026T1','2026-01-29','COMPLETED'),
 ('P1022','SUB-0005','EGLF','2026T2','2026-04-21','COMPLETED'),
 ('P1022','SUB-0004','EGLF','2026T3','2026-07-14','ENROLLED'),
 ('P1023','SUB-0001','EGLF','2026T1','2026-01-29','COMPLETED'),
 ('P1023','SUB-0002','EGLF','2026T1','2026-01-29','COMPLETED'),
 ('P1023','SUB-0006','EGLF','2026T2','2026-04-21','COMPLETED'),
 ('P1023','SUB-0007','EGLF','2026T4','2026-10-07','ENROLLED'),
 ('P1024','SUB-0001','IPSW','2026T1','2026-01-29','COMPLETED'),
 ('P1024','SUB-0008','IPSW','2026T2','2026-04-21','COMPLETED'),
 ('P1024','SUB-0003','IPSW','2026T3','2026-07-14','COMPLETED'),
 ('P1024','SUB-0004','IPSW','2026T3','2026-07-14','ENROLLED'),
 ('P1025','SUB-0001','IPSW','2026T1','2026-01-29','COMPLETED'),
 ('P1025','SUB-0002','IPSW','2026T2','2026-04-21','COMPLETED'),
 ('P1025','SUB-0005','IPSW','2026T2','2026-04-21','COMPLETED'),
 ('P1025','SUB-0004','IPSW','2026T3','2026-07-14','COMPLETED'),
 ('P1026','SUB-0001','IPSW','2026T1','2026-01-29','COMPLETED'),
 ('P1026','SUB-0002','IPSW','2026T2','2026-04-21','COMPLETED'),
 ('P1026','SUB-0003','IPSW','2026T3','2026-07-14','COMPLETED'),
 ('P1026','SUB-0006','IPSW','2026T3','2026-07-14','ENROLLED'),
 ('P1027','SUB-0002','RDLD','2026T1','2026-01-29','COMPLETED'),
 ('P1027','SUB-0001','RDLD','2026T2','2026-04-21','COMPLETED'),
 ('P1027','SUB-0006','RDLD','2026T3','2026-07-14','COMPLETED'),
 ('P1027','SUB-0004','RDLD','2026T3','2026-07-14','ENROLLED'),
 ('P1028','SUB-0002','RDLD','2026T1','2026-01-29','COMPLETED'),
 ('P1028','SUB-0001','RDLD','2026T2','2026-04-21','COMPLETED'),
 ('P1028','SUB-0003','RDLD','2026T2','2026-04-21','COMPLETED'),
 ('P1028','SUB-0007','RDLD','2026T3','2026-07-14','COMPLETED'),
 ('P1029','SUB-0002','RDLD','2026T1','2026-01-29','COMPLETED'),
 ('P1029','SUB-0001','RDLD','2026T2','2026-04-21','COMPLETED'),
 ('P1029','SUB-0005','RDLD','2026T3','2026-07-14','COMPLETED'),
 ('P1029','SUB-0008','RDLD','2026T4','2026-10-07','ENROLLED'),
 ('P1030','SUB-0001','CABO','2026T1','2026-01-29','COMPLETED'),
 ('P1030','SUB-0002','CABO','2026T2','2026-04-21','COMPLETED'),
 ('P1030','SUB-0005','CABO','2026T3','2026-07-14','COMPLETED'),
 ('P1030','SUB-0004','CABO','2026T4','2026-10-07','ENROLLED'),
 ('P1031','SUB-0001','CABO','2026T1','2026-01-29','COMPLETED'),
 ('P1031','SUB-0002','CABO','2026T2','2026-04-21','COMPLETED'),
 ('P1031','SUB-0008','CABO','2026T3','2026-07-14','COMPLETED'),
 ('P1031','SUB-0006','CABO','2026T4','2026-10-07','ENROLLED'),
 ('P1032','SUB-0001','CABO','2026T1','2026-01-29','COMPLETED'),
 ('P1032','SUB-0002','CABO','2026T2','2026-04-21','COMPLETED'),
 ('P1032','SUB-0005','CABO','2026T3','2026-07-14','ENROLLED'),
 ('P1032','SUB-0006','CABO','2026T4','2026-10-07','ENROLLED'),
 ('P1033','SUB-0001','TWMB','2026T1','2026-01-29','COMPLETED'),
 ('P1033','SUB-0002','TWMB','2026T2','2026-04-21','COMPLETED'),
 ('P1033','SUB-0005','TWMB','2026T3','2026-07-14','COMPLETED'),
 ('P1034','SUB-0001','TWMB','2026T1','2026-01-29','COMPLETED'),
 ('P1034','SUB-0002','TWMB','2026T2','2026-04-21','COMPLETED'),
 ('P1034','SUB-0005','TWMB','2026T3','2026-07-14','ENROLLED');

/* ---- Further subject enrolments for the original students ------------- */
INSERT INTO SUBJECT_ENROLMENT (student_person_id, subject_code, campus_code, term_code, enrolled_on, se_status) VALUES
 ('P1001','SUB-0003','EGLF','2026T3','2026-07-14','COMPLETED'),
 ('P1001','SUB-0007','EGLF','2026T4','2026-10-07','ENROLLED'),
 ('P1002','SUB-0006','EGLF','2026T2','2026-04-21','COMPLETED'),
 ('P1003','SUB-0002','IPSW','2026T2','2026-04-21','COMPLETED'),
 ('P1003','SUB-0004','IPSW','2026T3','2026-07-14','ENROLLED'),
 ('P1004','SUB-0003','IPSW','2026T3','2026-07-14','COMPLETED'),
 ('P1004','SUB-0006','IPSW','2026T3','2026-07-14','ENROLLED'),
 ('P1006','SUB-0002','RDLD','2026T1','2026-01-29','COMPLETED'),
 ('P1006','SUB-0004','RDLD','2026T3','2026-07-14','ENROLLED'),
 ('P1007','SUB-0002','RDLD','2026T1','2026-01-29','COMPLETED'),
 ('P1007','SUB-0005','RDLD','2026T3','2026-07-14','COMPLETED'),
 ('P1007','SUB-0008','RDLD','2026T4','2026-10-07','ENROLLED'),
 ('P1008','SUB-0001','CABO','2026T1','2026-01-29','COMPLETED'),
 ('P1008','SUB-0008','CABO','2026T3','2026-07-14','COMPLETED'),
 ('P1009','SUB-0001','CABO','2026T1','2026-01-29','COMPLETED'),
 ('P1009','SUB-0006','CABO','2026T4','2026-10-07','ENROLLED'),
 ('P1010','SUB-0001','CABO','2026T1','2026-01-29','COMPLETED'),
 ('P1010','SUB-0005','CABO','2026T3','2026-07-14','COMPLETED');

/* ---- Results. QCAA subjects carry a letter grade; VET units carry a
        competency outcome. Enrolments still in progress have no result,
        which is why the count of results is lower than the count of
        subject enrolments. ---------------------------------------------- */
INSERT INTO RESULT (student_person_id, subject_code, campus_code, term_code,
                    result_type, grade_letter, competency_outcome, awarded_date) VALUES
 ('P1021','SUB-0001','EGLF','2026T1','GRADE',     'A', NULL, '2026-04-08'),
 ('P1021','SUB-0002','EGLF','2026T1','GRADE',     'B', NULL, '2026-04-08'),
 ('P1021','SUB-0006','EGLF','2026T2','COMPETENCY',NULL,'C',  '2026-07-02'),
 ('P1021','SUB-0003','EGLF','2026T3','GRADE',     'A', NULL, '2026-09-24'),
 ('P1022','SUB-0001','EGLF','2026T1','GRADE',     'C', NULL, '2026-04-08'),
 ('P1022','SUB-0002','EGLF','2026T1','GRADE',     'C', NULL, '2026-04-08'),
 ('P1022','SUB-0005','EGLF','2026T2','COMPETENCY',NULL,'C',  '2026-07-02'),
 ('P1023','SUB-0001','EGLF','2026T1','GRADE',     'B', NULL, '2026-04-08'),
 ('P1023','SUB-0002','EGLF','2026T1','GRADE',     'A', NULL, '2026-04-08'),
 ('P1023','SUB-0006','EGLF','2026T2','COMPETENCY',NULL,'C',  '2026-07-02'),
 ('P1024','SUB-0001','IPSW','2026T1','GRADE',     'D', NULL, '2026-04-08'),
 ('P1024','SUB-0008','IPSW','2026T2','COMPETENCY',NULL,'C',  '2026-07-02'),
 ('P1024','SUB-0003','IPSW','2026T3','GRADE',     'C', NULL, '2026-09-24'),
 ('P1025','SUB-0001','IPSW','2026T1','GRADE',     'B', NULL, '2026-04-08'),
 ('P1025','SUB-0002','IPSW','2026T2','GRADE',     'C', NULL, '2026-07-02'),
 ('P1025','SUB-0005','IPSW','2026T2','COMPETENCY',NULL,'C',  '2026-07-02'),
 ('P1025','SUB-0004','IPSW','2026T3','GRADE',     'B', NULL, '2026-09-24'),
 ('P1026','SUB-0001','IPSW','2026T1','GRADE',     'C', NULL, '2026-04-08'),
 ('P1026','SUB-0002','IPSW','2026T2','GRADE',     'D', NULL, '2026-07-02'),
 ('P1026','SUB-0003','IPSW','2026T3','GRADE',     'C', NULL, '2026-09-24'),
 ('P1027','SUB-0002','RDLD','2026T1','GRADE',     'A', NULL, '2026-04-08'),
 ('P1027','SUB-0001','RDLD','2026T2','GRADE',     'B', NULL, '2026-07-02'),
 ('P1027','SUB-0006','RDLD','2026T3','COMPETENCY',NULL,'C',  '2026-09-24'),
 ('P1028','SUB-0002','RDLD','2026T1','GRADE',     'C', NULL, '2026-04-08'),
 ('P1028','SUB-0001','RDLD','2026T2','GRADE',     'C', NULL, '2026-07-02'),
 ('P1028','SUB-0003','RDLD','2026T2','GRADE',     'D', NULL, '2026-07-02'),
 ('P1028','SUB-0007','RDLD','2026T3','COMPETENCY',NULL,'C',  '2026-09-24'),
 ('P1029','SUB-0002','RDLD','2026T1','GRADE',     'B', NULL, '2026-04-08'),
 ('P1029','SUB-0001','RDLD','2026T2','GRADE',     'A', NULL, '2026-07-02'),
 ('P1029','SUB-0005','RDLD','2026T3','COMPETENCY',NULL,'C',  '2026-09-24'),
 ('P1030','SUB-0001','CABO','2026T1','GRADE',     'D', NULL, '2026-04-08'),
 ('P1030','SUB-0002','CABO','2026T2','GRADE',     'E', NULL, '2026-07-02'),
 ('P1030','SUB-0005','CABO','2026T3','COMPETENCY',NULL,'NYC','2026-09-24'),
 ('P1031','SUB-0001','CABO','2026T1','GRADE',     'C', NULL, '2026-04-08'),
 ('P1031','SUB-0002','CABO','2026T2','GRADE',     'C', NULL, '2026-07-02'),
 ('P1031','SUB-0008','CABO','2026T3','COMPETENCY',NULL,'C',  '2026-09-24'),
 ('P1032','SUB-0001','CABO','2026T1','GRADE',     'B', NULL, '2026-04-08'),
 ('P1032','SUB-0002','CABO','2026T2','GRADE',     'B', NULL, '2026-07-02'),
 ('P1033','SUB-0001','TWMB','2026T1','GRADE',     'C', NULL, '2026-04-08'),
 ('P1033','SUB-0002','TWMB','2026T2','GRADE',     'D', NULL, '2026-07-02'),
 ('P1033','SUB-0005','TWMB','2026T3','COMPETENCY',NULL,'C',  '2026-09-24'),
 ('P1034','SUB-0001','TWMB','2026T1','GRADE',     'B', NULL, '2026-04-08'),
 ('P1034','SUB-0002','TWMB','2026T2','GRADE',     'C', NULL, '2026-07-02'),
 ('P1001','SUB-0003','EGLF','2026T3','GRADE',     'B', NULL, '2026-09-24'),
 ('P1002','SUB-0006','EGLF','2026T2','COMPETENCY',NULL,'C',  '2026-07-02'),
 ('P1003','SUB-0002','IPSW','2026T2','GRADE',     'A', NULL, '2026-07-02'),
 ('P1004','SUB-0003','IPSW','2026T3','GRADE',     'D', NULL, '2026-09-24'),
 ('P1006','SUB-0002','RDLD','2026T1','GRADE',     'C', NULL, '2026-04-08'),
 ('P1007','SUB-0002','RDLD','2026T1','GRADE',     'A', NULL, '2026-04-08'),
 ('P1007','SUB-0005','RDLD','2026T3','COMPETENCY',NULL,'C',  '2026-09-24'),
 ('P1008','SUB-0001','CABO','2026T1','GRADE',     'D', NULL, '2026-04-08'),
 ('P1008','SUB-0008','CABO','2026T3','COMPETENCY',NULL,'NYC','2026-09-24'),
 ('P1009','SUB-0001','CABO','2026T1','GRADE',     'C', NULL, '2026-04-08'),
 ('P1010','SUB-0001','CABO','2026T1','GRADE',     'B', NULL, '2026-04-08'),
 ('P1010','SUB-0005','CABO','2026T3','COMPETENCY',NULL,'C',  '2026-09-24');

/* ---- A second qualification awarded ------------------------------------ */
INSERT INTO QUALIFICATION (qualification_id, student_person_id, program_code,
                           qualification_name, certificate_no, awarded_date) VALUES
 ('QUAL0002','P1024','PRG102','Certificate III in Business','BSB30120-2026-0418','2026-07-10');

/* ---- Placement agreements and placements ------------------------------
        Deliberately incomplete: many active students still have no
        placement recorded, which is exactly what query use case 3 exists
        to surface. ------------------------------------------------------ */
INSERT INTO PLACEMENT_AGREEMENT (agreement_id, signed_date, expiry_date, insurance_policy_no) VALUES
 ('AGR-0006','2026-04-14','2026-12-18','WPL-QLD-2026-0045'),
 ('AGR-0007','2026-04-14','2026-12-18','WPL-QLD-2026-0046'),
 ('AGR-0008','2026-07-06','2027-06-30','WPL-QLD-2026-0047'),
 ('AGR-0009','2026-07-06','2027-06-30','WPL-QLD-2026-0048'),
 ('AGR-0010','2026-07-06','2027-06-30','WPL-QLD-2026-0049'),
 ('AGR-0011','2026-02-10','2026-12-18','WPL-QLD-2026-0019');

INSERT INTO PLACEMENT (student_person_id, employer_abn, start_date, end_date, hours_per_week, agreement_id) VALUES
 ('P1022','29471058263','2026-04-27','2026-06-26',16,'AGR-0006'),
 ('P1025','51824753556','2026-04-27','2026-06-26',16,'AGR-0007'),
 ('P1029','41726395084','2026-07-20',NULL,          14,'AGR-0008'),
 ('P1030','29471058263','2026-07-20',NULL,          18,'AGR-0009'),
 ('P1033','55308914726','2026-07-20',NULL,          15,'AGR-0010'),
 ('P1021','62018475930','2026-02-17','2026-06-26',12,'AGR-0011');

/* ---- Invoices for the new students ------------------------------------- */
INSERT INTO INVOICE (invoice_no, account_no, student_person_id, term_code, issue_date, due_date, invoice_status) VALUES
 ('INV-26015','ACC-1009','P1021','2026T1','2026-02-02','2026-02-23','PAID'),
 ('INV-26016','ACC-1010','P1022','2026T1','2026-02-02','2026-02-23','PAID'),
 ('INV-26017','ACC-1011','P1023','2026T1','2026-02-02','2026-02-23','PART_PAID'),
 ('INV-26018','ACC-1012','P1024','2026T1','2026-02-02','2026-02-23','PAID'),
 ('INV-26019','ACC-1013','P1025','2026T1','2026-02-02','2026-02-23','ISSUED'),
 ('INV-26020','ACC-1014','P1026','2026T1','2026-02-02','2026-02-23','PAID'),
 ('INV-26021','ACC-1015','P1027','2026T1','2026-02-02','2026-02-23','PART_PAID'),
 ('INV-26022','ACC-1016','P1028','2026T1','2026-02-02','2026-02-23','PAID'),
 ('INV-26023','ACC-1017','P1029','2026T1','2026-02-02','2026-02-23','PAID'),
 ('INV-26024','ACC-1018','P1030','2026T1','2026-02-02','2026-02-23','ISSUED'),
 ('INV-26025','ACC-1019','P1031','2026T1','2026-02-02','2026-02-23','ISSUED'),
 ('INV-26026','ACC-1020','P1032','2026T1','2026-02-02','2026-02-23','PAID'),
 ('INV-26027','ACC-1021','P1033','2026T1','2026-02-02','2026-02-23','PAID'),
 ('INV-26028','ACC-1022','P1034','2026T1','2026-02-02','2026-02-23','PAID'),
 ('INV-26029','ACC-1009','P1021','2026T2','2026-04-24','2026-05-15','PAID'),
 ('INV-26030','ACC-1010','P1022','2026T2','2026-04-24','2026-05-15','PART_PAID'),
 ('INV-26031','ACC-1011','P1023','2026T2','2026-04-24','2026-05-15','ISSUED'),
 ('INV-26032','ACC-1012','P1024','2026T2','2026-04-24','2026-05-15','PAID'),
 ('INV-26033','ACC-1013','P1025','2026T2','2026-04-24','2026-05-15','ISSUED'),
 ('INV-26034','ACC-1014','P1026','2026T2','2026-04-24','2026-05-15','PAID'),
 ('INV-26035','ACC-1015','P1027','2026T2','2026-04-24','2026-05-15','PART_PAID'),
 ('INV-26036','ACC-1016','P1028','2026T2','2026-04-24','2026-05-15','PAID'),
 ('INV-26037','ACC-1017','P1029','2026T2','2026-04-24','2026-05-15','PART_PAID'),
 ('INV-26038','ACC-1018','P1030','2026T2','2026-04-24','2026-05-15','ISSUED'),
 ('INV-26039','ACC-1019','P1031','2026T2','2026-04-24','2026-05-15','ISSUED'),
 ('INV-26040','ACC-1020','P1032','2026T2','2026-04-24','2026-05-15','PAID'),
 ('INV-26041','ACC-1021','P1033','2026T2','2026-04-24','2026-05-15','PAID'),
 ('INV-26042','ACC-1022','P1034','2026T2','2026-04-24','2026-05-15','PART_PAID');

INSERT INTO INVOICE_LINE (invoice_no, line_no, description, line_amount) VALUES
 ('INV-26015',1,'Term 1 tuition contribution',        680.00),
 ('INV-26015',2,'Student resource levy',              145.00),
 ('INV-26016',1,'Term 1 tuition contribution',        680.00),
 ('INV-26016',2,'Construction PPE kit',               210.00),
 ('INV-26017',1,'Term 1 tuition contribution',        680.00),
 ('INV-26017',2,'Student resource levy',              145.00),
 ('INV-26018',1,'Term 1 tuition contribution',        680.00),
 ('INV-26019',1,'Term 1 tuition contribution',        680.00),
 ('INV-26019',2,'Student resource levy',              145.00),
 ('INV-26019',3,'Construction white card assessment', 120.00),
 ('INV-26020',1,'Term 1 tuition contribution',        680.00),
 ('INV-26021',1,'Term 1 tuition contribution',        680.00),
 ('INV-26021',2,'Business software licence',           95.00),
 ('INV-26022',1,'Term 1 tuition contribution',        680.00),
 ('INV-26023',1,'Term 1 tuition contribution',        680.00),
 ('INV-26023',2,'Student resource levy',              145.00),
 ('INV-26024',1,'Term 1 tuition contribution',        680.00),
 ('INV-26024',2,'Construction PPE kit',               210.00),
 ('INV-26025',1,'Term 1 tuition contribution',        680.00),
 ('INV-26025',2,'Student resource levy',              145.00),
 ('INV-26026',1,'Term 1 tuition contribution',        680.00),
 ('INV-26027',1,'Term 1 tuition contribution',        680.00),
 ('INV-26027',2,'Regional travel subsidy offset',      75.00),
 ('INV-26028',1,'Term 1 tuition contribution',        680.00),
 ('INV-26029',1,'Term 2 tuition contribution',        680.00),
 ('INV-26030',1,'Term 2 tuition contribution',        680.00),
 ('INV-26030',2,'Workplace placement travel subsidy',  90.00),
 ('INV-26031',1,'Term 2 tuition contribution',        680.00),
 ('INV-26031',2,'Student resource levy',              145.00),
 ('INV-26032',1,'Term 2 tuition contribution',        680.00),
 ('INV-26033',1,'Term 2 tuition contribution',        680.00),
 ('INV-26033',2,'Early childhood placement uniform',  185.00),
 ('INV-26034',1,'Term 2 tuition contribution',        680.00),
 ('INV-26035',1,'Term 2 tuition contribution',        680.00),
 ('INV-26035',2,'Business software licence',           95.00),
 ('INV-26036',1,'Term 2 tuition contribution',        680.00),
 ('INV-26037',1,'Term 2 tuition contribution',        680.00),
 ('INV-26037',2,'Student resource levy',              145.00),
 ('INV-26038',1,'Term 2 tuition contribution',        680.00),
 ('INV-26038',2,'Overdue account administration fee',  55.00),
 ('INV-26039',1,'Term 2 tuition contribution',        680.00),
 ('INV-26039',2,'Student resource levy',              145.00),
 ('INV-26039',3,'Overdue account administration fee',  55.00),
 ('INV-26040',1,'Term 2 tuition contribution',        680.00),
 ('INV-26041',1,'Term 2 tuition contribution',        680.00),
 ('INV-26042',1,'Term 2 tuition contribution',        680.00),
 ('INV-26042',2,'Regional travel subsidy offset',      75.00);

INSERT INTO PAYMENT (payment_id, invoice_no, paid_date, amount_paid, payment_method) VALUES
 ('PAY-26012','INV-26015','2026-02-10', 825.00,'EFT'),
 ('PAY-26013','INV-26016','2026-02-13', 890.00,'CARD'),
 ('PAY-26014','INV-26017','2026-02-19', 400.00,'BPAY'),
 ('PAY-26015','INV-26018','2026-02-10', 680.00,'EFT'),
 ('PAY-26016','INV-26020','2026-02-16', 680.00,'CARD'),
 ('PAY-26017','INV-26021','2026-02-20', 500.00,'CENTREPAY'),
 ('PAY-26018','INV-26022','2026-02-11', 680.00,'EFT'),
 ('PAY-26019','INV-26023','2026-02-15', 825.00,'BPAY'),
 ('PAY-26020','INV-26026','2026-02-12', 680.00,'EFT'),
 ('PAY-26021','INV-26027','2026-02-18', 755.00,'EFT'),
 ('PAY-26022','INV-26028','2026-02-18', 680.00,'EFT'),
 ('PAY-26023','INV-26029','2026-05-06', 680.00,'EFT'),
 ('PAY-26024','INV-26030','2026-05-11', 350.00,'CENTREPAY'),
 ('PAY-26025','INV-26030','2026-06-08', 200.00,'CENTREPAY'),
 ('PAY-26026','INV-26032','2026-05-05', 680.00,'CARD'),
 ('PAY-26027','INV-26034','2026-05-09', 680.00,'EFT'),
 ('PAY-26028','INV-26035','2026-05-14', 300.00,'BPAY'),
 ('PAY-26029','INV-26036','2026-05-07', 680.00,'EFT'),
 ('PAY-26030','INV-26037','2026-05-13', 425.00,'CENTREPAY'),
 ('PAY-26031','INV-26040','2026-05-08', 680.00,'CARD'),
 ('PAY-26032','INV-26041','2026-05-12', 680.00,'EFT'),
 ('PAY-26033','INV-26042','2026-05-15', 500.00,'CARD');


/* ==========================================================================
   PART 4 - ALTER, UPDATE AND DROP DEMONSTRATIONS
   --------------------------------------------------------------------------
   These statements demonstrate schema evolution and data maintenance on a
   live database, as required by the assessment rubric. Each one reflects a
   realistic administrative event at The Industry School.
   ========================================================================== */

/* ---- ALTER: the school introduces preferred names on student records --- */
ALTER TABLE PERSON ADD COLUMN preferred_name VARCHAR(40);

UPDATE PERSON
SET    preferred_name = 'Tali'
WHERE  person_id = 'P1001';

UPDATE PERSON
SET    preferred_name = given_name
WHERE  preferred_name IS NULL;

/* ---- ALTER: QCAA now requires the funding source on every enrolment ---- */
ALTER TABLE ENROLMENT ADD COLUMN funding_source VARCHAR(12) DEFAULT 'VETiS';

/* ---- UPDATE: a trainer renews their blue card -------------------------- */
UPDATE STAFF
SET    blue_card_expiry = '2029-09-30'
WHERE  staff_no = 'E100005';

/* ---- UPDATE: settle an outstanding account ----------------------------- */
UPDATE INVOICE
SET    invoice_status = 'PAID'
WHERE  invoice_no = 'INV-26010'
   AND (SELECT COALESCE(SUM(amount_paid), 0) FROM PAYMENT P WHERE P.invoice_no = INVOICE.invoice_no)
     >= (SELECT SUM(line_amount) FROM INVOICE_LINE L WHERE L.invoice_no = INVOICE.invoice_no);

/* ---- UPDATE: a student transfers campus for their program enrolment ---- */
UPDATE ENROLMENT
SET    campus_code = 'RDLD'
WHERE  student_person_id = 'P1010'
   AND program_code = 'PRG103';

/* ---- ON UPDATE CASCADE demonstration ----------------------------------
   Re-coding the Caboolture campus propagates automatically to ENROLMENT and
   COURSE_OFFERING because every foreign key was declared ON UPDATE CASCADE.
   Without CASCADE this single statement would raise a constraint violation.
   ----------------------------------------------------------------------- */
UPDATE CAMPUS
SET    campus_code = 'CBLT'
WHERE  campus_code = 'CABO';

/* ---- DROP: remove the staging table used for the spreadsheet migration -
   The Assignment 1 problem statement describes administrative data being
   dispersed across unconnected spreadsheets. A staging table is created to
   land that legacy extract, and dropped once the data has been reconciled.
   ----------------------------------------------------------------------- */
CREATE TABLE LEGACY_ENROLMENT_STAGING (
    row_id           INTEGER PRIMARY KEY,
    legacy_student   VARCHAR(60),
    legacy_program   VARCHAR(60),
    legacy_campus    VARCHAR(40),
    source_worksheet VARCHAR(60)
);

INSERT INTO LEGACY_ENROLMENT_STAGING (row_id, legacy_student, legacy_program, legacy_campus, source_worksheet) VALUES
 (1,'Nguyen, Tahlia','Cert III Business','Eagle Farm','2026_enrolments_v7_FINAL.xlsx'),
 (2,'Okafor, Jayden','Cert II Construction','Eagle Farm','2026_enrolments_v7_FINAL.xlsx');

DROP TABLE LEGACY_ENROLMENT_STAGING;

/* ---- ALTER ... RENAME COLUMN ------------------------------------------
   Change request: the Data Quality Officer reviewed the migration extract
   and found the column named legacy_campus actually holds the campus
   DESCRIPTION from the spreadsheet, not a campus code. The column is renamed
   before the reconciliation team works with it, so that its name states what
   it contains. This is a metadata correction: no row values change.

   Applied to a staging table on purpose, so that the permanent schema stays
   exactly as drawn in the EER and UML diagrams.
   ----------------------------------------------------------------------- */
CREATE TABLE LEGACY_RESULT_STAGING (
    row_id          INTEGER PRIMARY KEY,
    legacy_student  VARCHAR(60),
    legacy_subject  VARCHAR(60),
    legacy_campus   VARCHAR(40),
    legacy_outcome  VARCHAR(20)
);

INSERT INTO LEGACY_RESULT_STAGING (row_id, legacy_student, legacy_subject, legacy_campus, legacy_outcome) VALUES
 (1,'Nguyen, Tahlia','Essential English','Eagle Farm Campus','B'),
 (2,'Okafor, Jayden','Essential Maths',  'Eagle Farm Campus','D'),
 (3,'Fletcher, Mia', 'Essential English','Ipswich Campus',   'A');

ALTER TABLE LEGACY_RESULT_STAGING RENAME COLUMN legacy_campus TO legacy_campus_description;

/* ---- ALTER ... RENAME TO, then reverted --------------------------------
   Change request: during a naming-standards review the Data Governance group
   proposed renaming HOST_EMPLOYER to PLACEMENT_EMPLOYER, on the argument that
   "host" is jargon. The rename was applied, then reverted a week later when
   the group accepted that "host employer" is the term used in the QCAA and
   ASQA documentation the school must align to.

   Both statements are kept because the reversal is the instructive part.
   SQLite 3.25 and later rewrites foreign key references in other tables when
   a table is renamed, so PLACEMENT followed the table across both renames
   without any manual repair. The schema therefore ends exactly as the
   diagrams show it.
   ----------------------------------------------------------------------- */
ALTER TABLE HOST_EMPLOYER RENAME TO PLACEMENT_EMPLOYER;
ALTER TABLE PLACEMENT_EMPLOYER RENAME TO HOST_EMPLOYER;

/* ---- DROP INDEX, then rebuilt -----------------------------------------
   Change request: the Business Manager reported that the nightly fee-import
   job had slowed noticeably. Bulk inserts into INVOICE must update every
   index on the table, so the composite index supporting the overdue-accounts
   report is dropped for the duration of the load and rebuilt afterwards.

   This is a physical-level operation only. Dropping the index changes how
   fast query use case 2 runs; it never changes which invoices that query
   returns.
   ----------------------------------------------------------------------- */
DROP INDEX IX_INVOICE_DUE_STATUS;

/* ... bulk load would run here ... */

CREATE INDEX IX_INVOICE_DUE_STATUS ON INVOICE (due_date, invoice_status);

/* Drop the second staging table now that reconciliation is complete. */
DROP TABLE LEGACY_RESULT_STAGING;


/* ==========================================================================
   PART 5 - VIEWS FOR DERIVED ATTRIBUTE TYPES
   --------------------------------------------------------------------------
   Age and invoice totals are DERIVED attribute types in the EER model
   (dashed ovals). They are computed rather than stored, so that the stored
   data can never contradict itself.
   ========================================================================== */

CREATE VIEW V_STUDENT_PROFILE AS
SELECT s.student_no,
       p.person_id,
       p.given_name || ' ' || p.family_name AS full_name,
       p.date_of_birth,
       CAST((julianday('2026-09-04') - julianday(p.date_of_birth)) / 365.25 AS INTEGER) AS age_years,
       CASE WHEN (julianday('2026-09-04') - julianday(p.date_of_birth)) / 365.25 < 18
            THEN 'Y' ELSE 'N' END AS is_minor,
       s.year_level
FROM   STUDENT s
JOIN   PERSON  p ON s.person_id = p.person_id;

CREATE VIEW V_INVOICE_BALANCE AS
SELECT i.invoice_no,
       i.account_no,
       i.student_person_id,
       i.term_code,
       i.due_date,
       i.invoice_status,
       COALESCE(l.invoice_total, 0)  AS invoice_total,
       COALESCE(pm.total_paid,   0)  AS total_paid,
       COALESCE(l.invoice_total, 0) - COALESCE(pm.total_paid, 0) AS balance_owing
FROM   INVOICE i
LEFT OUTER JOIN (SELECT invoice_no, SUM(line_amount) AS invoice_total
                 FROM   INVOICE_LINE GROUP BY invoice_no) l  ON i.invoice_no = l.invoice_no
LEFT OUTER JOIN (SELECT invoice_no, SUM(amount_paid)  AS total_paid
                 FROM   PAYMENT      GROUP BY invoice_no) pm ON i.invoice_no = pm.invoice_no;


/* ==========================================================================
   PART 6 - QUERY USE CASES
   ========================================================================== */

/* --------------------------------------------------------------------------
   USE CASE 1 (SIMPLE) - Blue card compliance sweep
   --------------------------------------------------------------------------
   SCENARIO
   Under Queensland's Working with Children (Blue Card) system, no staff
   member may work with students on an expired card. Each term the
   Compliance Officer runs a sweep for cards expiring in the current
   half-year, restricted to the frontline teaching workforce and excluding
   the Principal, who has no supervisor.

   Single table. The WHERE clause combines FIVE operator families:
   BETWEEN, LIKE, IN, IS NOT NULL and the Boolean operator AND.
   -------------------------------------------------------------------------- */
SELECT staff_no,
       position_title,
       employment_type,
       blue_card_expiry
FROM   STAFF
WHERE  blue_card_expiry BETWEEN '2026-07-01' AND '2026-12-31'
  AND  position_title LIKE '%Trainer%'
  AND  employment_type IN ('Full-time','Part-time','Casual')
  AND  supervisor_person_id IS NOT NULL
ORDER  BY blue_card_expiry ASC;


/* --------------------------------------------------------------------------
   USE CASE 2 (SIMPLE) - Outstanding accounts ahead of the QCAA census
   --------------------------------------------------------------------------
   SCENARIO
   Before the census date the Business Manager lists invoices that are past
   due and not yet settled, so that payment plans can be offered before any
   enrolment is placed at risk.

   Single table. The WHERE clause combines a comparison operator, IN, NOT
   LIKE, and a bracketed OR inside an AND, demonstrating operator precedence
   handled explicitly.
   -------------------------------------------------------------------------- */
SELECT invoice_no,
       account_no,
       term_code,
       issue_date,
       due_date,
       invoice_status
FROM   INVOICE
WHERE  due_date < '2026-09-04'
  AND  invoice_status IN ('ISSUED','PART_PAID')
  AND  invoice_no NOT LIKE '%VOID%'
  AND  (term_code = '2026T1' OR term_code = '2026T2')
ORDER  BY due_date ASC, invoice_no ASC;


/* --------------------------------------------------------------------------
   USE CASE 3 (MODERATELY COMPLEX) - Workplace placement coverage by campus
   --------------------------------------------------------------------------
   SCENARIO
   Every student in a VET pathway must complete structured workplace
   learning. The Workplace Learning Coordinator needs a campus-by-campus list
   of ACTIVE students showing their placement host, and critically, the
   students who have NO placement at all. Those students are the ones at risk
   of not meeting their program requirements.

   Joins six tables. LEFT OUTER JOIN is essential: an inner join would
   silently hide exactly the students the report exists to find, because
   students without a placement have no matching PLACEMENT row.
   -------------------------------------------------------------------------- */
SELECT c.campus_name,
       s.student_no,
       p.family_name || ', ' || p.given_name AS student_name,
       pr.program_name,
       COALESCE(he.employer_name, 'NO PLACEMENT RECORDED') AS placement_host,
       pl.start_date
FROM   ENROLMENT en
INNER  JOIN STUDENT s        ON en.student_person_id = s.person_id
INNER  JOIN PERSON  p        ON s.person_id          = p.person_id
INNER  JOIN CAMPUS  c        ON en.campus_code       = c.campus_code
INNER  JOIN PROGRAM pr       ON en.program_code      = pr.program_code
LEFT   OUTER JOIN PLACEMENT pl      ON s.person_id    = pl.student_person_id
LEFT   OUTER JOIN HOST_EMPLOYER he  ON pl.employer_abn = he.employer_abn
WHERE  en.enrolment_status = 'ACTIVE'
ORDER  BY c.campus_name ASC, p.family_name ASC;


/* --------------------------------------------------------------------------
   USE CASE 4 (COMPLEX) - Campuses carrying above-average tuition debt
   --------------------------------------------------------------------------
   SCENARIO
   The Business Manager must decide where to deploy a limited financial
   hardship support budget. The question is: which campuses carry a total
   outstanding tuition balance greater than the average outstanding balance
   per campus across the whole school?

   Uses a nested query in the HAVING clause, itself built on a derived table
   in the FROM clause (an aggregate of an aggregate), plus the aggregate
   functions SUM, AVG and COUNT. Correlating an invoice back to a campus
   requires walking the CATEGORIZATION: an account is held by a student or by
   a guardian, so both routes must be considered.
   -------------------------------------------------------------------------- */
SELECT c.campus_name,
       COUNT(DISTINCT ib.invoice_no)   AS unsettled_invoices,
       COUNT(DISTINCT ib.student_person_id) AS students_affected,
       ROUND(SUM(ib.balance_owing), 2) AS campus_balance_owing,
       ROUND(AVG(ib.balance_owing), 2) AS avg_balance_per_invoice
FROM   V_INVOICE_BALANCE ib
INNER  JOIN ENROLMENT en ON ib.student_person_id  = en.student_person_id
                        AND en.enrolment_status   = 'ACTIVE'
INNER  JOIN CAMPUS    c  ON en.campus_code        = c.campus_code
WHERE  ib.balance_owing > 0
GROUP  BY c.campus_name
HAVING SUM(ib.balance_owing) > (
           /* Outer subquery: the average campus debt.
              Inner derived table: one total per campus.
              This is an aggregate of an aggregate, which cannot be written
              in a single flat query. */
           SELECT AVG(campus_totals.per_campus_total)
           FROM ( SELECT en2.campus_code,
                         SUM(ib2.balance_owing) AS per_campus_total
                  FROM   V_INVOICE_BALANCE ib2
                  INNER  JOIN ENROLMENT en2 ON ib2.student_person_id = en2.student_person_id
                                           AND en2.enrolment_status  = 'ACTIVE'
                  WHERE  ib2.balance_owing > 0
                  GROUP  BY en2.campus_code ) AS campus_totals
       )
ORDER  BY campus_balance_owing DESC;
