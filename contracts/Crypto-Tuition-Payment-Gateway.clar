(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-OWNER-ONLY (err u100))
(define-constant ERR-NOT-FOUND (err u101))
(define-constant ERR-ALREADY-EXISTS (err u102))
(define-constant ERR-INSUFFICIENT-FUNDS (err u103))
(define-constant ERR-INVALID-AMOUNT (err u104))
(define-constant ERR-PAYMENT-FAILED (err u105))
(define-constant ERR-ALREADY-PAID (err u106))
(define-constant ERR-INVALID-SEMESTER (err u107))
(define-constant ERR-WITHDRAWAL-FAILED (err u108))
(define-constant ERR-SCHOLARSHIP-NOT-FOUND (err u109))
(define-constant ERR-INVALID-PERCENTAGE (err u110))
(define-constant ERR-INSTALLMENT-NOT-FOUND (err u111))
(define-constant ERR-INSTALLMENT-ALREADY-EXISTS (err u112))
(define-constant ERR-INSTALLMENT-NOT-DUE (err u113))
(define-constant ERR-INVALID-INSTALLMENT-COUNT (err u114))
(define-constant ERR-INSTALLMENT-PLAN-INACTIVE (err u115))

(define-data-var total-students uint u0)
(define-data-var total-fees-collected uint u0)
(define-data-var contract-paused bool false)
(define-data-var current-semester uint u1)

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

(define-map semester-totals
    { semester: uint }
    {
        total-collected: uint,
        total-students: uint,
        active: bool,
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

(define-data-var next-payment-id uint u1)
(define-data-var next-installment-plan-id uint u1)

(define-map scholarships
    {
        student-id: uint,
        semester: uint,
    }
    {
        scholarship-type: (string-ascii 50),
        discount-percentage: uint,
        max-discount-amount: uint,
        awarded-date: uint,
        awarded-by: principal,
        active: bool,
    }
)

(define-map installment-plans
    { plan-id: uint }
    {
        student-id: uint,
        semester: uint,
        total-amount: uint,
        installment-count: uint,
        installment-amount: uint,
        interval-blocks: uint,
        start-date: uint,
        created-date: uint,
        active: bool,
    }
)

(define-map installment-payments
    {
        plan-id: uint,
        installment-number: uint,
    }
    {
        due-date: uint,
        amount: uint,
        paid: bool,
        payment-date: uint,
        payment-id: uint,
    }
)

(define-map student-installment-plans
    {
        student-id: uint,
        semester: uint,
    }
    { plan-id: uint }
)

(define-read-only (get-contract-owner)
    CONTRACT-OWNER
)

(define-read-only (is-contract-paused)
    (var-get contract-paused)
)

(define-read-only (get-total-students)
    (var-get total-students)
)

(define-read-only (get-total-fees-collected)
    (var-get total-fees-collected)
)

(define-read-only (get-current-semester)
    (var-get current-semester)
)

(define-read-only (get-student-info (student-id uint))
    (map-get? students { student-id: student-id })
)

(define-read-only (get-student-by-address (wallet-address principal))
    (match (map-get? student-addresses { wallet-address: wallet-address })
        student-data (get-student-info (get student-id student-data))
        none
    )
)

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

(define-read-only (get-semester-totals (semester uint))
    (map-get? semester-totals { semester: semester })
)

(define-read-only (get-payment-history (payment-id uint))
    (map-get? payment-history { payment-id: payment-id })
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

(define-read-only (is-payment-overdue
        (program (string-ascii 50))
        (semester uint)
    )
    (match (get-fee-structure program semester)
        fee-info (> burn-block-height (get due-date fee-info))
        false
    )
)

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
        (var-set current-semester semester)
        (ok semester)
    )
)

(define-public (register-student
        (name (string-ascii 50))
        (email (string-ascii 100))
        (program (string-ascii 50))
    )
    (let ((student-id (+ (var-get total-students) u1)))
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
        (asserts!
            (is-none (map-get? student-addresses { wallet-address: tx-sender }))
            ERR-ALREADY-EXISTS
        )
        (map-set students { student-id: student-id } {
            wallet-address: tx-sender,
            name: name,
            email: email,
            program: program,
            enrollment-date: burn-block-height,
            active: true,
        })
        (map-set student-addresses { wallet-address: tx-sender } { student-id: student-id })
        (var-set total-students student-id)
        (ok student-id)
    )
)

(define-public (add-student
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

(define-public (pay-tuition-stx (semester uint))
    (let ((student-data (unwrap! (get-student-by-address tx-sender) ERR-NOT-FOUND)))
        (asserts! (not (var-get contract-paused)) ERR-PAYMENT-FAILED)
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

(define-public (make-partial-payment-stx
        (semester uint)
        (amount uint)
    )
    (let ((student-data (unwrap! (get-student-by-address tx-sender) ERR-NOT-FOUND)))
        (asserts! (not (var-get contract-paused)) ERR-PAYMENT-FAILED)
        (asserts! (get active student-data) ERR-NOT-FOUND)
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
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
                        (let ((new-total (+ (get amount-paid existing-payment) amount)))
                            (asserts! (<= new-total total-fee) ERR-INVALID-AMOUNT)
                            (try! (stx-transfer? amount tx-sender
                                (as-contract tx-sender)
                            ))
                            (map-set student-payments {
                                student-id: student-id,
                                semester: semester,
                            } {
                                amount-paid: new-total,
                                payment-date: current-time,
                                payment-method: "STX",
                                transaction-id: "STX-PAYMENT",
                                late-fee-paid: (if (>= new-total total-fee)
                                    late-fee-amount
                                    u0
                                ),
                                fully-paid: (>= new-total total-fee),
                            })
                            (map-set payment-history { payment-id: payment-id } {
                                student-id: student-id,
                                semester: semester,
                                amount: amount,
                                payment-date: current-time,
                                payment-method: "STX",
                                transaction-id: "STX-PAYMENT",
                            })
                            (var-set next-payment-id (+ payment-id u1))
                            (var-set total-fees-collected
                                (+ (var-get total-fees-collected) amount)
                            )
                            (update-semester-totals semester amount)
                            (ok new-total)
                        )
                    )
                    (begin
                        (asserts! (<= amount total-fee) ERR-INVALID-AMOUNT)
                        (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))
                        (map-set student-payments {
                            student-id: student-id,
                            semester: semester,
                        } {
                            amount-paid: amount,
                            payment-date: current-time,
                            payment-method: "STX",
                            transaction-id: "STX-PAYMENT",
                            late-fee-paid: u0,
                            fully-paid: (>= amount total-fee),
                        })
                        (map-set payment-history { payment-id: payment-id } {
                            student-id: student-id,
                            semester: semester,
                            amount: amount,
                            payment-date: current-time,
                            payment-method: "STX",
                            transaction-id: "STX-PAYMENT",
                        })
                        (var-set next-payment-id (+ payment-id u1))
                        (var-set total-fees-collected
                            (+ (var-get total-fees-collected) amount)
                        )
                        (update-semester-totals semester amount)
                        (ok amount)
                    )
                )
            )
        )
    )
)

(define-public (record-btc-payment
        (student-id uint)
        (semester uint)
        (amount uint)
        (transaction-id (string-ascii 100))
    )
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (match (get-student-info student-id)
            student-data (let ((program (get program student-data)))
                (match (get-fee-structure program semester)
                    fee-info (let (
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
                                (let ((new-total (+ (get amount-paid existing-payment) amount)))
                                    (map-set student-payments {
                                        student-id: student-id,
                                        semester: semester,
                                    } {
                                        amount-paid: new-total,
                                        payment-date: current-time,
                                        payment-method: "BTC",
                                        transaction-id: transaction-id,
                                        late-fee-paid: (if (>= new-total total-fee)
                                            late-fee-amount
                                            u0
                                        ),
                                        fully-paid: (>= new-total total-fee),
                                    })
                                    (map-set payment-history { payment-id: payment-id } {
                                        student-id: student-id,
                                        semester: semester,
                                        amount: amount,
                                        payment-date: current-time,
                                        payment-method: "BTC",
                                        transaction-id: transaction-id,
                                    })
                                    (var-set next-payment-id (+ payment-id u1))
                                    (var-set total-fees-collected
                                        (+ (var-get total-fees-collected) amount)
                                    )
                                    (update-semester-totals semester amount)
                                    (ok new-total)
                                )
                            )
                            (begin
                                (map-set student-payments {
                                    student-id: student-id,
                                    semester: semester,
                                } {
                                    amount-paid: amount,
                                    payment-date: current-time,
                                    payment-method: "BTC",
                                    transaction-id: transaction-id,
                                    late-fee-paid: (if (>= amount total-fee)
                                        late-fee-amount
                                        u0
                                    ),
                                    fully-paid: (>= amount total-fee),
                                })
                                (map-set payment-history { payment-id: payment-id } {
                                    student-id: student-id,
                                    semester: semester,
                                    amount: amount,
                                    payment-date: current-time,
                                    payment-method: "BTC",
                                    transaction-id: transaction-id,
                                })
                                (var-set next-payment-id (+ payment-id u1))
                                (var-set total-fees-collected
                                    (+ (var-get total-fees-collected) amount)
                                )
                                (update-semester-totals semester amount)
                                (ok amount)
                            )
                        )
                    )
                    ERR-NOT-FOUND
                )
            )
            ERR-NOT-FOUND
        )
    )
)

(define-private (update-semester-totals
        (semester uint)
        (amount uint)
    )
    (match (get-semester-totals semester)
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

(define-private (calculate-next-due-date-helper
        (installment-number uint)
        (acc {
            plan-id: uint,
            start-date: uint,
            interval-blocks: uint,
            next-unpaid: uint,
            installment-count: uint,
        })
    )
    (let (
            (plan-id (get plan-id acc))
            (current-next (get next-unpaid acc))
            (installment-count (get installment-count acc))
        )
        (if (and
                (> installment-number u0)
                (<= installment-number installment-count)
                (is-eq current-next u0)
            )
            (match (get-installment-payment plan-id installment-number)
                payment-data (if (get paid payment-data)
                    acc
                    (merge acc { next-unpaid: (+ (get start-date acc)
                        (* (- installment-number u1) (get interval-blocks acc))
                    ) }
                    )
                )
                (merge acc { next-unpaid: (+ (get start-date acc)
                    (* (- installment-number u1) (get interval-blocks acc))
                ) }
                )
            )
            acc
        )
    )
)

(define-private (check-installment-status-helper
        (installment-number uint)
        (acc {
            plan-id: uint,
            paid-count: uint,
            total-count: uint,
            status: (string-ascii 10),
        })
    )
    (let (
            (plan-id (get plan-id acc))
            (total-count (get total-count acc))
            (current-paid (get paid-count acc))
        )
        (if (and
                (> installment-number u0)
                (<= installment-number total-count)
            )
            (match (get-installment-payment plan-id installment-number)
                payment-data (if (get paid payment-data)
                    (merge acc { paid-count: (+ current-paid u1) })
                    acc
                )
                acc
            )
            (if (is-eq current-paid total-count)
                (merge acc { status: "COMPLETED" })
                acc
            )
        )
    )
)

(define-private (setup-installment-payments
        (plan-id uint)
        (installment-count uint)
        (installment-amount uint)
        (start-date uint)
        (interval-blocks uint)
    )
    (fold setup-single-installment (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12) {
        plan-id: plan-id,
        installment-amount: installment-amount,
        start-date: start-date,
        interval-blocks: interval-blocks,
        installment-count: installment-count,
        current-installment: u0,
    })
)

(define-private (setup-single-installment
        (installment-number uint)
        (acc {
            plan-id: uint,
            installment-amount: uint,
            start-date: uint,
            interval-blocks: uint,
            installment-count: uint,
            current-installment: uint,
        })
    )
    (let (
            (plan-id (get plan-id acc))
            (installment-count (get installment-count acc))
            (current-installment (get current-installment acc))
        )
        (if (and
                (> installment-number u0)
                (<= installment-number installment-count)
                (is-eq current-installment (- installment-number u1))
            )
            (let ((due-date (+ (get start-date acc)
                    (* (- installment-number u1) (get interval-blocks acc))
                )))
                (map-set installment-payments {
                    plan-id: plan-id,
                    installment-number: installment-number,
                } {
                    due-date: due-date,
                    amount: (get installment-amount acc),
                    paid: false,
                    payment-date: u0,
                    payment-id: u0,
                })
                (merge acc { current-installment: installment-number })
            )
            acc
        )
    )
)

(define-public (withdraw-funds (amount uint))
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
        (asserts! (> amount u0) ERR-INVALID-AMOUNT)
        (asserts! (<= amount (stx-get-balance (as-contract tx-sender)))
            ERR-INSUFFICIENT-FUNDS
        )
        (match (as-contract (stx-transfer? amount tx-sender CONTRACT-OWNER))
            success (ok amount)
            error
            ERR-WITHDRAWAL-FAILED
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
                error
                ERR-WITHDRAWAL-FAILED
            )
        )
    )
)

(define-read-only (get-contract-balance)
    (stx-get-balance (as-contract tx-sender))
)

(define-read-only (get-student-outstanding-balance
        (student-id uint)
        (semester uint)
    )
    (match (get-student-info student-id)
        student-data (let ((program (get program student-data)))
            (match (get-fee-structure program semester)
                fee-info (let ((total-fee (calculate-total-fee program semester)))
                    (match (get-student-payment student-id semester)
                        payment-info (if (get fully-paid payment-info)
                            u0
                            (- total-fee (get amount-paid payment-info))
                        )
                        total-fee
                    )
                )
                u0
            )
        )
        u0
    )
)

(define-read-only (get-student-payment-status
        (student-id uint)
        (semester uint)
    )
    (match (get-student-payment student-id semester)
        payment-info (if (get fully-paid payment-info)
            "PAID"
            "PARTIAL"
        )
        "UNPAID"
    )
)

(define-read-only (get-next-payment-id)
    (var-get next-payment-id)
)

(define-read-only (get-installment-plan (plan-id uint))
    (map-get? installment-plans { plan-id: plan-id })
)

(define-read-only (get-student-installment-plan
        (student-id uint)
        (semester uint)
    )
    (match (map-get? student-installment-plans {
        student-id: student-id,
        semester: semester,
    })
        plan-ref (get-installment-plan (get plan-id plan-ref))
        none
    )
)

(define-read-only (get-installment-payment
        (plan-id uint)
        (installment-number uint)
    )
    (map-get? installment-payments {
        plan-id: plan-id,
        installment-number: installment-number,
    })
)

(define-read-only (calculate-next-installment-due-date (plan-id uint))
    (match (get-installment-plan plan-id)
        plan-data (let (
                (start-date (get start-date plan-data))
                (interval-blocks (get interval-blocks plan-data))
                (installment-count (get installment-count plan-data))
                (result (fold calculate-next-due-date-helper
                    (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12) {
                    plan-id: plan-id,
                    start-date: start-date,
                    interval-blocks: interval-blocks,
                    next-unpaid: u0,
                    installment-count: installment-count,
                }))
            )
            (some (get next-unpaid result))
        )
        none
    )
)

(define-read-only (get-installment-plan-status (plan-id uint))
    (match (get-installment-plan plan-id)
        plan-data (if (get active plan-data)
            (let (
                    (total-count (get installment-count plan-data))
                    (result (fold check-installment-status-helper
                        (list u1 u2 u3 u4 u5 u6 u7 u8 u9 u10 u11 u12) {
                        plan-id: plan-id,
                        paid-count: u0,
                        total-count: total-count,
                        status: "ACTIVE",
                    }))
                )
                (get status result)
            )
            "INACTIVE"
        )
        "NOT-FOUND"
    )
)

(define-read-only (get-scholarship
        (student-id uint)
        (semester uint)
    )
    (map-get? scholarships {
        student-id: student-id,
        semester: semester,
    })
)

(define-read-only (calculate-scholarship-discount
        (program (string-ascii 50))
        (semester uint)
        (student-id uint)
    )
    (match (get-fee-structure program semester)
        fee-info (match (get-scholarship student-id semester)
            scholarship-info (if (get active scholarship-info)
                (let (
                        (base-fee (get fee-amount fee-info))
                        (discount-percentage (get discount-percentage scholarship-info))
                        (max-discount (get max-discount-amount scholarship-info))
                        (percentage-discount (/ (* base-fee discount-percentage) u100))
                    )
                    (if (> percentage-discount max-discount)
                        max-discount
                        percentage-discount
                    )
                )
                u0
            )
            u0
        )
        u0
    )
)

(define-read-only (calculate-discounted-fee
        (program (string-ascii 50))
        (semester uint)
        (student-id uint)
    )
    (match (get-fee-structure program semester)
        fee-info (let (
                (base-fee (get fee-amount fee-info))
                (late-fee (if (> burn-block-height (get due-date fee-info))
                    (get late-fee fee-info)
                    u0
                ))
                (scholarship-discount (calculate-scholarship-discount program semester student-id))
                (discounted-base (- base-fee scholarship-discount))
            )
            (+ discounted-base late-fee)
        )
        u0
    )
)

(define-public (grant-scholarship
        (student-id uint)
        (semester uint)
        (scholarship-type (string-ascii 50))
        (discount-percentage uint)
        (max-discount-amount uint)
    )
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
        (asserts! (<= discount-percentage u100) ERR-INVALID-PERCENTAGE)
        (asserts! (> discount-percentage u0) ERR-INVALID-PERCENTAGE)
        (asserts! (> max-discount-amount u0) ERR-INVALID-AMOUNT)
        (asserts! (is-some (get-student-info student-id)) ERR-NOT-FOUND)
        (map-set scholarships {
            student-id: student-id,
            semester: semester,
        } {
            scholarship-type: scholarship-type,
            discount-percentage: discount-percentage,
            max-discount-amount: max-discount-amount,
            awarded-date: burn-block-height,
            awarded-by: tx-sender,
            active: true,
        })
        (ok true)
    )
)

(define-public (revoke-scholarship
        (student-id uint)
        (semester uint)
    )
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
        (match (get-scholarship student-id semester)
            scholarship-info (begin
                (map-set scholarships {
                    student-id: student-id,
                    semester: semester,
                }
                    (merge scholarship-info { active: false })
                )
                (ok true)
            )
            ERR-SCHOLARSHIP-NOT-FOUND
        )
    )
)

(define-public (create-installment-plan
        (student-id uint)
        (semester uint)
        (installment-count uint)
        (interval-blocks uint)
        (start-date uint)
    )
    (let ((plan-id (var-get next-installment-plan-id)))
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
        (asserts! (and (> installment-count u0) (<= installment-count u12))
            ERR-INVALID-INSTALLMENT-COUNT
        )
        (asserts! (> interval-blocks u0) ERR-INVALID-AMOUNT)
        (asserts! (>= start-date burn-block-height) ERR-INVALID-AMOUNT)
        (asserts! (is-some (get-student-info student-id)) ERR-NOT-FOUND)
        (asserts! (is-none (get-student-installment-plan student-id semester))
            ERR-INSTALLMENT-ALREADY-EXISTS
        )
        (match (get-student-info student-id)
            student-data (let ((program (get program student-data)))
                (match (get-fee-structure program semester)
                    fee-info (let (
                            (total-fee (calculate-total-fee program semester))
                            (installment-amount (/ total-fee installment-count))
                        )
                        (map-set installment-plans { plan-id: plan-id } {
                            student-id: student-id,
                            semester: semester,
                            total-amount: total-fee,
                            installment-count: installment-count,
                            installment-amount: installment-amount,
                            interval-blocks: interval-blocks,
                            start-date: start-date,
                            created-date: burn-block-height,
                            active: true,
                        })
                        (map-set student-installment-plans {
                            student-id: student-id,
                            semester: semester,
                        } { plan-id: plan-id }
                        )
                        (let ((setup-result (setup-installment-payments plan-id installment-count
                                installment-amount start-date
                                interval-blocks
                            )))
                            (var-set next-installment-plan-id (+ plan-id u1))
                            (ok plan-id)
                        )
                    )
                    ERR-NOT-FOUND
                )
            )
            ERR-NOT-FOUND
        )
    )
)

(define-public (pay-installment
        (plan-id uint)
        (installment-number uint)
    )
    (match (get-installment-plan plan-id)
        plan-data (begin
            (asserts! (get active plan-data) ERR-INSTALLMENT-PLAN-INACTIVE)
            (let ((student-id (get student-id plan-data)))
                (match (get-student-info student-id)
                    student-info (begin
                        (asserts!
                            (is-eq tx-sender (get wallet-address student-info))
                            ERR-OWNER-ONLY
                        )
                        (asserts! (not (var-get contract-paused))
                            ERR-PAYMENT-FAILED
                        )
                        (match (get-installment-payment plan-id installment-number)
                            payment-data (begin
                                (asserts! (not (get paid payment-data))
                                    ERR-ALREADY-PAID
                                )
                                (asserts!
                                    (<= (get due-date payment-data)
                                        burn-block-height
                                    )
                                    ERR-INSTALLMENT-NOT-DUE
                                )
                                (let (
                                        (amount (get amount payment-data))
                                        (payment-id (var-get next-payment-id))
                                        (semester (get semester plan-data))
                                    )
                                    (try! (stx-transfer? amount tx-sender
                                        (as-contract tx-sender)
                                    ))
                                    (map-set installment-payments {
                                        plan-id: plan-id,
                                        installment-number: installment-number,
                                    }
                                        (merge payment-data {
                                            paid: true,
                                            payment-date: burn-block-height,
                                            payment-id: payment-id,
                                        })
                                    )
                                    (map-set payment-history { payment-id: payment-id } {
                                        student-id: student-id,
                                        semester: semester,
                                        amount: amount,
                                        payment-date: burn-block-height,
                                        payment-method: "STX",
                                        transaction-id: "INSTALLMENT-STX",
                                    })
                                    (var-set next-payment-id (+ payment-id u1))
                                    (var-set total-fees-collected
                                        (+ (var-get total-fees-collected) amount)
                                    )
                                    (update-semester-totals semester amount)
                                    (ok amount)
                                )
                            )
                            ERR-INSTALLMENT-NOT-FOUND
                        )
                    )
                    ERR-NOT-FOUND
                )
            )
        )
        ERR-INSTALLMENT-NOT-FOUND
    )
)

(define-public (deactivate-installment-plan
        (student-id uint)
        (semester uint)
    )
    (begin
        (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-OWNER-ONLY)
        (match (get-student-installment-plan student-id semester)
            plan-data (let ((plan-id (get plan-id
                    (unwrap!
                        (map-get? student-installment-plans {
                            student-id: student-id,
                            semester: semester,
                        })
                        ERR-INSTALLMENT-NOT-FOUND
                    ))))
                (map-set installment-plans { plan-id: plan-id }
                    (merge plan-data { active: false })
                )
                (ok true)
            )
            ERR-INSTALLMENT-NOT-FOUND
        )
    )
)
