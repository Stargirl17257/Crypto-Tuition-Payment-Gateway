;; Crypto Tuition Payment Gateway with Integrated Grading System
;; A comprehensive smart contract for educational institutions to manage
;; tuition payments, student enrollment, course management, and academic grading.

;; CONTRACT OWNER
(define-constant CONTRACT-OWNER tx-sender)

;; PAYMENT SYSTEM ERROR CONSTANTS
(define-constant ERR-OWNER-ONLY (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-ALREADY-EXISTS (err u102))
(define-constant ERR-INSUFFICIENT-FUNDS (err u103))
(define-constant ERR-INVALID-AMOUNT (err u104))
(define-constant ERR-PAYMENT-FAILED (err u105))
(define-constant ERR-ALREADY-PAID (err u106))
(define-constant ERR-INVALID-SEMESTER (err u107))
(define-constant ERR-CONTRACT-PAUSED (err u108))

;; GRADING SYSTEM ERROR CONSTANTS
(define-constant ERR-NOT-INSTRUCTOR (err u200))
(define-constant ERR-STUDENT-NOT-FOUND (err u201))
(define-constant ERR-COURSE-NOT-FOUND (err u202))
(define-constant ERR-INVALID-GRADE (err u203))
(define-constant ERR-ALREADY-ENROLLED (err u204))
(define-constant ERR-NOT-ENROLLED (err u205))
(define-constant ERR-COURSE-INACTIVE (err u206))
(define-constant ERR-INVALID-CREDITS (err u207))

;; GRADE POINT CONSTANTS (multiplied by 100 for precision)
(define-constant GRADE-A u400)  ;; 4.00
(define-constant GRADE-B u300)  ;; 3.00
(define-constant GRADE-C u200)  ;; 2.00
(define-constant GRADE-D u100)  ;; 1.00
(define-constant GRADE-F u0)    ;; 0.00

;; SYSTEM STATE VARIABLES
(define-data-var total-students uint u0)
(define-data-var total-fees-collected uint u0)
(define-data-var contract-paused bool false)
(define-data-var current-semester uint u1)
(define-data-var course-counter uint u0)
(define-data-var next-payment-id uint u1)

;; STUDENT MANAGEMENT
(define-map students
    { student-id: uint }
    {
        wallet-address: principal,
        name: (string-ascii 50),
        email: (string-ascii 100),
        program: (string-ascii 50),
        enrollment-date: uint,
        active: bool,
    }
)

(define-map student-addresses
    { wallet-address: principal }
    { student-id: uint }
)

;; TUITION FEE STRUCTURE
(define-map fee-structure
    {
        program: (string-ascii 50),
        semester: uint,
    }
    {
        fee-amount: uint,
        due-date: uint,
        late-fee: uint,
        active: bool,
    }
)

;; PAYMENT TRACKING
(define-map student-payments
    {
        student-id: uint,
        semester: uint,
    }
    {
        amount-paid: uint,
        payment-date: uint,
        payment-method: (string-ascii 10),
        transaction-id: (string-ascii 100),
        late-fee-paid: uint,
        fully-paid: bool,
    }
)

(define-map payment-history
    { payment-id: uint }
    {
        student-id: uint,
        semester: uint,
        amount: uint,
        payment-date: uint,
        payment-method: (string-ascii 10),
        transaction-id: (string-ascii 100),
    }
)

;; SEMESTER TOTALS
(define-map semester-totals
    { semester: uint }
    {
        total-collected: uint,
        total-students: uint,
        active: bool,
    }
)

;; GRADING SYSTEM DATA STRUCTURES

;; INSTRUCTOR REGISTRY
(define-map instructors
    principal
    { 
        authorized: bool, 
        name: (string-ascii 50),
        department: (string-ascii 30),
        hire-date: uint 
    }
)

;; COURSE REGISTRY
(define-map courses
    uint
    { 
        name: (string-ascii 50), 
        credits: uint, 
        instructor: principal, 
        department: (string-ascii 30),
        active: bool,
        created-date: uint 
    }
)

;; COURSE ENROLLMENT TRACKING
(define-map enrollments 
    { student: principal, course-id: uint, semester: uint }
    { 
        enrolled: bool, 
        grade: (string-ascii 1), 
        grade-points: uint, 
        instructor: principal,
        enrollment-date: uint,
        credits: uint 
    }
)

;; STUDENT GPA TRACKING (per semester)
(define-map student-gpa
    { student: principal, semester: uint }
    { 
        total-points: uint, 
        total-credits: uint, 
        gpa: uint,  ;; multiplied by 100 for precision
        courses-completed: uint,
        last-updated: uint 
    }
)

;; CUMULATIVE GPA TRACKING
(define-map student-cumulative-gpa
    { student: principal }
    {
        total-points: uint,
        total-credits: uint,
        cumulative-gpa: uint,  ;; multiplied by 100 for precision
        total-courses: uint,
        last-updated: uint
    }
)

;; READ-ONLY FUNCTIONS - SYSTEM INFO

(define-read-only (get-contract-owner)
    CONTRACT-OWNER
)

(define-read-only (is-contract-paused)
    (var-get contract-paused)
)

(define-read-only (get-current-semester)
    (var-get current-semester)
)

(define-read-only (get-total-students)
    (var-get total-students)
)

(define-read-only (get-total-fees-collected)
    (var-get total-fees-collected)
)

(define-read-only (get-contract-balance)
    (stx-get-balance (as-contract tx-sender))
)

;; READ-ONLY FUNCTIONS - STUDENT INFO

(define-read-only (get-student-info (student-id uint))
    (map-get? students { student-id: student-id })
)

(define-read-only (get-student-by-address (wallet-address principal))
    (match (map-get? student-addresses { wallet-address: wallet-address })
        student-data (get-student-info (get student-id student-data))
        none
    )
)

;; READ-ONLY FUNCTIONS - PAYMENT INFO

(define-read-only (get-fee-structure
        (program (string-ascii 50))
        (semester uint)
    )
    (map-get? fee-structure {
        program: program,
        semester: semester,
    })
)

(define-read-only (get-student-payment
        (student-id uint)
        (semester uint)
    )
    (map-get? student-payments {
        student-id: student-id,
        semester: semester,
    })
)

(define-read-only (calculate-total-fee
        (program (string-ascii 50))
        (semester uint)
    )
    (match (get-fee-structure program semester)
        fee-info (let ((current-time burn-block-height))
            (if (> current-time (get due-date fee-info))
                (+ (get fee-amount fee-info) (get late-fee fee-info))
                (get fee-amount fee-info)
            )
        )
        u0
    )
)

;; READ-ONLY FUNCTIONS - GRADING SYSTEM

(define-read-only (is-instructor (wallet principal))
    (match (map-get? instructors wallet)
        instructor-data (get authorized instructor-data)
        false
    )
)

(define-read-only (get-instructor-info (wallet principal))
    (map-get? instructors wallet)
)

(define-read-only (get-course-info (course-id uint))
    (map-get? courses course-id)
)

(define-read-only (get-enrollment 
        (student principal) 
        (course-id uint) 
        (semester uint)
    )
    (map-get? enrollments {
        student: student,
        course-id: course-id,
        semester: semester
    })
)

(define-read-only (get-student-semester-gpa (student principal) (semester uint))
    (map-get? student-gpa {
        student: student,
        semester: semester
    })
)

(define-read-only (get-student-cumulative-gpa (student principal))
    (map-get? student-cumulative-gpa { student: student })
)

(define-read-only (get-grade-points (grade (string-ascii 1)))
    (if (is-eq grade "A")
        GRADE-A
        (if (is-eq grade "B")
            GRADE-B
            (if (is-eq grade "C")
                GRADE-C
                (if (is-eq grade "D")
                    GRADE-D
                    GRADE-F
                )
            )
        )
    )
)

(define-read-only (calculate-gpa (total-points uint) (total-credits uint))
    (if (> total-credits u0)
        (/ total-points total-credits)
        u0
    )
)

;; PUBLIC FUNCTIONS - SYSTEM ADMINISTRATION

(define-public (toggle-contract-pause)
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
        (var-set contract-paused (not (var-get contract-paused)))
        (ok (var-get contract-paused))
    )
)

(define-public (set-current-semester (semester uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
        (asserts! (> semester u0) ERR-INVALID-SEMESTER)
        (var-set current-semester semester)
        (ok semester)
    )
)

;; PUBLIC FUNCTIONS - STUDENT MANAGEMENT

(define-public (register-student
        (wallet-address principal)
        (name (string-ascii 50))
        (email (string-ascii 100))
        (program (string-ascii 50))
    )
    (let ((student-id (+ (var-get total-students) u1)))
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
        (asserts!
            (is-none (map-get? student-addresses { wallet-address: wallet-address }))
            ERR-ALREADY-EXISTS
        )
        (map-set students { student-id: student-id } {
            wallet-address: wallet-address,
            name: name,
            email: email,
            program: program,
            enrollment-date: burn-block-height,
            active: true,
        })
        (map-set student-addresses { wallet-address: wallet-address } { student-id: student-id })
        (var-set total-students student-id)
        (ok student-id)
    )
)

(define-public (deactivate-student (student-id uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
        (match (map-get? students { student-id: student-id })
            student-data (begin
                (map-set students { student-id: student-id }
                    (merge student-data { active: false })
                )
                (ok true)
            )
            ERR-NOT-FOUND
        )
    )
)

;; PUBLIC FUNCTIONS - FEE STRUCTURE MANAGEMENT

(define-public (set-fee-structure
        (program (string-ascii 50))
        (semester uint)
        (fee-amount uint)
        (due-date uint)
        (late-fee uint)
    )
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
        (asserts! (> fee-amount u0) ERR-INVALID-AMOUNT)
        (asserts! (> due-date burn-block-height) ERR-INVALID-AMOUNT)
        (map-set fee-structure {
            program: program,
            semester: semester,
        } {
            fee-amount: fee-amount,
            due-date: due-date,
            late-fee: late-fee,
            active: true,
        })
        (ok true)
    )
)

;; PUBLIC FUNCTIONS - PAYMENT PROCESSING

(define-public (pay-tuition-stx (semester uint))
    (let ((student-data (unwrap! (get-student-by-address tx-sender) ERR-NOT-FOUND)))
        (asserts! (not (var-get contract-paused)) ERR-CONTRACT-PAUSED)
        (asserts! (get active student-data) ERR-NOT-FOUND)
        (let (
                (student-record (unwrap!
                    (map-get? student-addresses { wallet-address: tx-sender })
                    ERR-NOT-FOUND
                ))
                (student-id (get student-id student-record))
                (program (get program student-data))
                (fee-info (unwrap! (get-fee-structure program semester) ERR-NOT-FOUND))
            )
            (let (
                    (current-time burn-block-height)
                    (is-late (> current-time (get due-date fee-info)))
                    (base-fee (get fee-amount fee-info))
                    (late-fee-amount (if is-late
                        (get late-fee fee-info)
                        u0
                    ))
                    (total-fee (+ base-fee late-fee-amount))
                    (payment-id (var-get next-payment-id))
                )
                (match (get-student-payment student-id semester)
                    existing-payment (if (get fully-paid existing-payment)
                        ERR-ALREADY-PAID
                        (let ((remaining-amount (- total-fee (get amount-paid existing-payment))))
                            (try! (stx-transfer? remaining-amount tx-sender
                                (as-contract tx-sender)
                            ))
                            (map-set student-payments {
                                student-id: student-id,
                                semester: semester,
                            } {
                                amount-paid: total-fee,
                                payment-date: current-time,
                                payment-method: "STX",
                                transaction-id: "STX-PAYMENT",
                                late-fee-paid: late-fee-amount,
                                fully-paid: true,
                            })
                            (map-set payment-history { payment-id: payment-id } {
                                student-id: student-id,
                                semester: semester,
                                amount: remaining-amount,
                                payment-date: current-time,
                                payment-method: "STX",
                                transaction-id: "STX-PAYMENT",
                            })
                            (var-set next-payment-id (+ payment-id u1))
                            (var-set total-fees-collected
                                (+ (var-get total-fees-collected)
                                    remaining-amount
                                ))
                            (update-semester-totals semester remaining-amount)
                            (ok total-fee)
                        )
                    )
                    (begin
                        (try! (stx-transfer? total-fee tx-sender
                            (as-contract tx-sender)
                        ))
                        (map-set student-payments {
                            student-id: student-id,
                            semester: semester,
                        } {
                            amount-paid: total-fee,
                            payment-date: current-time,
                            payment-method: "STX",
                            transaction-id: "STX-PAYMENT",
                            late-fee-paid: late-fee-amount,
                            fully-paid: true,
                        })
                        (map-set payment-history { payment-id: payment-id } {
                            student-id: student-id,
                            semester: semester,
                            amount: total-fee,
                            payment-date: current-time,
                            payment-method: "STX",
                            transaction-id: "STX-PAYMENT",
                        })
                        (var-set next-payment-id (+ payment-id u1))
                        (var-set total-fees-collected
                            (+ (var-get total-fees-collected) total-fee)
                        )
                        (update-semester-totals semester total-fee)
                        (ok total-fee)
                    )
                )
            )
        )
    )
)

;; PUBLIC FUNCTIONS - GRADING SYSTEM ADMINISTRATION

(define-public (authorize-instructor
        (instructor-wallet principal)
        (name (string-ascii 50))
        (department (string-ascii 30))
    )
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
        (map-set instructors instructor-wallet {
            authorized: true,
            name: name,
            department: department,
            hire-date: burn-block-height
        })
        (ok true)
    )
)

(define-public (revoke-instructor-authorization (instructor-wallet principal))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
        (match (map-get? instructors instructor-wallet)
            instructor-data (begin
                (map-set instructors instructor-wallet
                    (merge instructor-data { authorized: false })
                )
                (ok true)
            )
            ERR-NOT-INSTRUCTOR
        )
    )
)

(define-public (register-course
        (name (string-ascii 50))
        (credits uint)
        (department (string-ascii 30))
    )
    (let ((course-id (+ (var-get course-counter) u1)))
        (asserts! (is-instructor tx-sender) ERR-NOT-INSTRUCTOR)
        (asserts! (and (> credits u0) (<= credits u6)) ERR-INVALID-CREDITS)
        (map-set courses course-id {
            name: name,
            credits: credits,
            instructor: tx-sender,
            department: department,
            active: true,
            created-date: burn-block-height
        })
        (var-set course-counter course-id)
        (ok course-id)
    )
)

(define-public (deactivate-course (course-id uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
        (match (map-get? courses course-id)
            course-data (begin
                (map-set courses course-id
                    (merge course-data { active: false })
                )
                (ok true)
            )
            ERR-COURSE-NOT-FOUND
        )
    )
)

;; PUBLIC FUNCTIONS - COURSE ENROLLMENT

(define-public (enroll-student-in-course
        (student-wallet principal)
        (course-id uint)
        (semester uint)
    )
    (begin
        (asserts! (is-instructor tx-sender) ERR-NOT-INSTRUCTOR)
        (let ((course-data (unwrap! (get-course-info course-id) ERR-COURSE-NOT-FOUND)))
            (asserts! (get active course-data) ERR-COURSE-INACTIVE)
            (asserts! 
                (is-none (get-enrollment student-wallet course-id semester))
                ERR-ALREADY-ENROLLED
            )
            (map-set enrollments {
                student: student-wallet,
                course-id: course-id,
                semester: semester
            } {
                enrolled: true,
                grade: "",
                grade-points: u0,
                instructor: tx-sender,
                enrollment-date: burn-block-height,
                credits: (get credits course-data)
            })
            (ok true)
        )
    )
)

;; PUBLIC FUNCTIONS - GRADE RECORDING

(define-public (record-grade
        (student-wallet principal)
        (course-id uint)
        (semester uint)
        (grade (string-ascii 1))
    )
    (begin
        (asserts! (is-instructor tx-sender) ERR-NOT-INSTRUCTOR)
        (asserts! 
            (or (is-eq grade "A")
                (or (is-eq grade "B")
                    (or (is-eq grade "C")
                        (or (is-eq grade "D")
                            (is-eq grade "F")
                        )
                    )
                )
            )
            ERR-INVALID-GRADE
        )
        (match (get-enrollment student-wallet course-id semester)
            enrollment-data (begin
                (asserts! (get enrolled enrollment-data) ERR-NOT-ENROLLED)
                (let ((grade-points (get-grade-points grade)))
                    (map-set enrollments {
                        student: student-wallet,
                        course-id: course-id,
                        semester: semester
                    } (merge enrollment-data {
                        grade: grade,
                        grade-points: grade-points
                    }))
                    (update-student-gpa student-wallet semester)
                    (update-cumulative-gpa student-wallet)
                    (ok true)
                )
            )
            ERR-NOT-ENROLLED
        )
    )
)

;; PRIVATE FUNCTIONS

(define-private (update-semester-totals
        (semester uint)
        (amount uint)
    )
    (match (map-get? semester-totals { semester: semester })
        existing-totals (map-set semester-totals { semester: semester } {
            total-collected: (+ (get total-collected existing-totals) amount),
            total-students: (get total-students existing-totals),
            active: true,
        })
        (map-set semester-totals { semester: semester } {
            total-collected: amount,
            total-students: u1,
            active: true,
        })
    )
)


;; Simplified GPA calculation functions
(define-private (update-student-gpa (student principal) (semester uint))
    ;; Simplified version - would need full enrollment iteration in production
    (let (
        (gpa-record {
            total-points: u0,
            total-credits: u0,
            gpa: u0,
            courses-completed: u0,
            last-updated: burn-block-height
        })
    )
        (map-set student-gpa {
            student: student,
            semester: semester
        } gpa-record)
        u0
    )
)

(define-private (update-cumulative-gpa (student principal))
    ;; Simplified version - would need full enrollment iteration in production
    (let (
        (cumulative-record {
            total-points: u0,
            total-credits: u0,
            cumulative-gpa: u0,
            total-courses: u0,
            last-updated: burn-block-height
        })
    )
        (map-set student-cumulative-gpa { student: student } cumulative-record)
        u0
    )
)

;; PUBLIC FUNCTIONS - FUNDS WITHDRAWAL

(define-public (withdraw-funds (amount uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (asserts! (<= amount (stx-get-balance (as-contract tx-sender)))
            ERR-INSUFFICIENT-FUNDS
        )
        (match (as-contract (stx-transfer? amount tx-sender CONTRACT-OWNER))
            success (ok amount)
            error ERR-PAYMENT-FAILED
        )
    )
)

(define-public (withdraw-all-funds)
    (let ((balance (stx-get-balance (as-contract tx-sender))))
        (begin
            (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
            (asserts! (> balance u0) ERR-INSUFFICIENT-FUNDS)
            (match (as-contract (stx-transfer? balance tx-sender CONTRACT-OWNER))
                success (ok balance)
                error ERR-PAYMENT-FAILED
            )
        )
    )
)
