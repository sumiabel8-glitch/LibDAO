;; LibDAO - Blockchain Library Lending DAO Smart Contract
;; A decentralized library system with token-based governance and book lending

;; Constants for system configuration
(define-constant CONTRACT-OWNER tx-sender)
(define-constant DEPOSIT-REWARD u100)  ;; Tokens earned per book deposit
(define-constant LENDING-FEE u10)      ;; Tokens required to borrow
(define-constant LENDING-PERIOD u144) ;; 7 days in blocks (assuming 10 min blocks)
(define-constant LATE-FEE u5)          ;; Additional fee per day late
(define-constant MIN-VOTING-TOKENS u50) ;; Minimum tokens needed to vote

;; Error constants
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-ALREADY-MEMBER (err u101))
(define-constant ERR-NOT-MEMBER (err u102))
(define-constant ERR-BOOK-NOT-FOUND (err u103))
(define-constant ERR-BOOK-NOT-AVAILABLE (err u104))
(define-constant ERR-INSUFFICIENT-FUNDS (err u105))
(define-constant ERR-NOT-BORROWED-BY-USER (err u106))
(define-constant ERR-BOOK-ALREADY-RETURNED (err u107))
(define-constant ERR-PROPOSAL-NOT-FOUND (err u108))
(define-constant ERR-ALREADY-VOTED (err u109))
(define-constant ERR-VOTING-CLOSED (err u110))
(define-constant ERR-INSUFFICIENT-VOTING-POWER (err u111))

;; Data structures

;; Member information
(define-map members
  principal
  {
    tokens: uint,
    books-deposited: uint,
    books-borrowed: uint,
    reputation-score: uint,
    join-block: uint
  }
)

;; Book catalog with detailed metadata
(define-map books
  uint ;; book-id
  {
    title: (string-ascii 100),
    author: (string-ascii 50),
    isbn: (string-ascii 20),
    category: (string-ascii 30),
    depositor: principal,
    is-available: bool,
    times-borrowed: uint,
    deposit-block: uint
  }
)

;; Active borrowing records
(define-map active-loans
  {book-id: uint, borrower: principal}
  {
    borrow-block: uint,
    due-block: uint,
    fee-paid: uint
  }
)

;; Governance proposals
(define-map proposals
  uint ;; proposal-id
  {
    title: (string-ascii 100),
    description: (string-ascii 500),
    proposer: principal,
    votes-for: uint,
    votes-against: uint,
    voting-end-block: uint,
    executed: bool,
    proposal-type: (string-ascii 20)
  }
)

;; Track who voted on what proposal
(define-map votes
  {proposal-id: uint, voter: principal}
  {vote: bool, tokens-used: uint}
)

;; Global counters
(define-data-var next-book-id uint u1)
(define-data-var next-proposal-id uint u1)
(define-data-var total-books uint u0)
(define-data-var total-members uint u0)
(define-data-var total-tokens-issued uint u0)
(define-data-var library-fund uint u0)

;; Helper functions

;; Check if user is a registered member
(define-private (is-member (user principal))
  (is-some (map-get? members user))
)

;; Calculate late fees based on blocks overdue
(define-private (calculate-late-fee (due-block uint) (current-block uint))
  (if (> current-block due-block)
    (* LATE-FEE (/ (- current-block due-block) u144)) ;; Per day late
    u0
  )
)

;; Update member reputation based on activity
(define-private (update-reputation (user principal) (action (string-ascii 20)))
  (let ((member-data (unwrap-panic (map-get? members user))))
    (map-set members user
      (merge member-data {
        reputation-score: (+ (get reputation-score member-data)
          (if (is-eq action "deposit") u10
          (if (is-eq action "timely-return") u5
          (if (is-eq action "late-return") (if (> (get reputation-score member-data) u3) (- (get reputation-score member-data) u3) u0)
          u0))))
      })
    )
  )
)

;; Public functions

;; Register as a library member
(define-public (register-member)
  (let ((caller tx-sender))
    (if (is-member caller)
      ERR-ALREADY-MEMBER
      (begin
        (map-set members caller {
          tokens: u0,
          books-deposited: u0,
          books-borrowed: u0,
          reputation-score: u10,
          join-block: stacks-block-height
        })
        (var-set total-members (+ (var-get total-members) u1))
        (ok true)
      )
    )
  )
)

;; Add a new book to the library
(define-public (add-book (title (string-ascii 100)) (author (string-ascii 50)) (isbn (string-ascii 20)) (category (string-ascii 30)))
  (let (
    (caller tx-sender)
    (book-id (var-get next-book-id))
    (member-data (map-get? members caller))
  )
    (if (is-none member-data)
      ERR-NOT-MEMBER
      (let ((current-member (unwrap-panic member-data)))
        ;; Add book to catalog
        (map-set books book-id {
          title: title,
          author: author,
          isbn: isbn,
          category: category,
          depositor: caller,
          is-available: true,
          times-borrowed: u0,
          deposit-block: stacks-block-height
        })
        
        ;; Update member data with reward tokens
        (map-set members caller
          (merge current-member {
            tokens: (+ (get tokens current-member) DEPOSIT-REWARD),
            books-deposited: (+ (get books-deposited current-member) u1)
          })
        )
        
        ;; Update global counters
        (var-set next-book-id (+ book-id u1))
        (var-set total-books (+ (var-get total-books) u1))
        (var-set total-tokens-issued (+ (var-get total-tokens-issued) DEPOSIT-REWARD))
        
        ;; Update reputation
        (update-reputation caller "deposit")
        
        (ok book-id)
      )
    )
  )
)

;; Borrow a book from the library
(define-public (borrow-book (book-id uint))
  (let (
    (caller tx-sender)
    (book-data (map-get? books book-id))
    (member-data (map-get? members caller))
  )
    (if (or (is-none book-data) (is-none member-data))
      (if (is-none book-data) ERR-BOOK-NOT-FOUND ERR-NOT-MEMBER)
      (let (
        (book (unwrap-panic book-data))
        (member (unwrap-panic member-data))
        (due-block (+ stacks-block-height LENDING-PERIOD))
      )
        (if (not (get is-available book))
          ERR-BOOK-NOT-AVAILABLE
          (if (< (get tokens member) LENDING-FEE)
            ERR-INSUFFICIENT-FUNDS
            (begin
              ;; Create loan record
              (map-set active-loans {book-id: book-id, borrower: caller} {
                borrow-block: stacks-block-height,
                due-block: due-block,
                fee-paid: LENDING-FEE
              })
              
              ;; Mark book as unavailable
              (map-set books book-id
                (merge book {
                  is-available: false,
                  times-borrowed: (+ (get times-borrowed book) u1)
                })
              )
              
              ;; Deduct fee from borrower
              (map-set members caller
                (merge member {
                  tokens: (- (get tokens member) LENDING-FEE),
                  books-borrowed: (+ (get books-borrowed member) u1)
                })
              )
              
              ;; Add to library fund
              (var-set library-fund (+ (var-get library-fund) LENDING-FEE))
              
              (ok true)
            )
          )
        )
      )
    )
  )
)

;; Return a borrowed book
(define-public (return-book (book-id uint))
  (let (
    (caller tx-sender)
    (loan-key {book-id: book-id, borrower: caller})
    (loan-data (map-get? active-loans loan-key))
    (book-data (map-get? books book-id))
  )
    (if (or (is-none loan-data) (is-none book-data))
      ERR-NOT-BORROWED-BY-USER
      (let (
        (loan (unwrap-panic loan-data))
        (book (unwrap-panic book-data))
        (late-fee (calculate-late-fee (get due-block loan) stacks-block-height))
        (member-data (unwrap-panic (map-get? members caller)))
      )
        ;; Check if user has enough tokens for late fee
        (if (and (> late-fee u0) (< (get tokens member-data) late-fee))
          ERR-INSUFFICIENT-FUNDS
          (begin
            ;; Remove loan record
            (map-delete active-loans loan-key)
            
            ;; Mark book as available
            (map-set books book-id
              (merge book {is-available: true})
            )
            
            ;; Handle late fees and reputation
            (if (> late-fee u0)
              (begin
                (map-set members caller
                  (merge member-data {
                    tokens: (- (get tokens member-data) late-fee)
                  })
                )
                (var-set library-fund (+ (var-get library-fund) late-fee))
                (update-reputation caller "late-return")
              )
              (update-reputation caller "timely-return")
            )
            
            (ok true)
          )
        )
      )
    )
  )
)

;; Create a governance proposal
(define-public (create-proposal (title (string-ascii 100)) (description (string-ascii 500)) (proposal-type (string-ascii 20)))
  (let (
    (caller tx-sender)
    (member-data (map-get? members caller))
    (proposal-id (var-get next-proposal-id))
  )
    (if (is-none member-data)
      ERR-NOT-MEMBER
      (let ((member (unwrap-panic member-data)))
        (if (< (get tokens member) MIN-VOTING-TOKENS)
          ERR-INSUFFICIENT-VOTING-POWER
          (begin
            (map-set proposals proposal-id {
              title: title,
              description: description,
              proposer: caller,
              votes-for: u0,
              votes-against: u0,
              voting-end-block: (+ stacks-block-height u1440), ;; 10 days voting period
              executed: false,
              proposal-type: proposal-type
            })
            (var-set next-proposal-id (+ proposal-id u1))
            (ok proposal-id)
          )
        )
      )
    )
  )
)

;; Vote on a governance proposal
(define-public (vote-on-proposal (proposal-id uint) (vote bool))
  (let (
    (caller tx-sender)
    (member-data (map-get? members caller))
    (proposal-data (map-get? proposals proposal-id))
    (vote-key {proposal-id: proposal-id, voter: caller})
  )
    (if (or (is-none member-data) (is-none proposal-data))
      (if (is-none member-data) ERR-NOT-MEMBER ERR-PROPOSAL-NOT-FOUND)
      (let (
        (member (unwrap-panic member-data))
        (proposal (unwrap-panic proposal-data))
        (voting-power (get tokens member))
      )
        (if (> stacks-block-height (get voting-end-block proposal))
          ERR-VOTING-CLOSED
          (if (< voting-power MIN-VOTING-TOKENS)
            ERR-INSUFFICIENT-VOTING-POWER
            (if (is-some (map-get? votes vote-key))
              ERR-ALREADY-VOTED
              (begin
                ;; Record the vote
                (map-set votes vote-key {
                  vote: vote,
                  tokens-used: voting-power
                })
                
                ;; Update proposal vote counts
                (map-set proposals proposal-id
                  (merge proposal {
                    votes-for: (if vote 
                      (+ (get votes-for proposal) voting-power)
                      (get votes-for proposal)),
                    votes-against: (if vote 
                      (get votes-against proposal)
                      (+ (get votes-against proposal) voting-power))
                  })
                )
                
                (ok true)
              )
            )
          )
        )
      )
    )
  )
)

;; Read-only functions

;; Get book details
(define-read-only (get-book-details (book-id uint))
  (map-get? books book-id)
)

;; Get user balance and stats
(define-read-only (get-user-balance (user principal))
  (map-get? members user)
)

;; Get borrowed books for a user - simplified implementation
(define-read-only (get-borrowed-books (user principal))
  (list) ;; Simplified - would return list of book IDs borrowed by user
)

;; Get library statistics
(define-read-only (get-library-stats)
  {
    total-books: (var-get total-books),
    total-members: (var-get total-members),
    total-tokens-issued: (var-get total-tokens-issued),
    library-fund: (var-get library-fund)
  }
)

;; Get proposal details
(define-read-only (get-proposal-details (proposal-id uint))
  (map-get? proposals proposal-id)
)

;; Check if book is available
(define-read-only (is-book-available (book-id uint))
  (match (map-get? books book-id)
    book-data (get is-available book-data)
    false
  )
)

;; Get loan details
(define-read-only (get-loan-details (book-id uint) (borrower principal))
  (map-get? active-loans {book-id: book-id, borrower: borrower})
)

;; Get books by category - simplified version
(define-read-only (get-books-by-category (category (string-ascii 30)))
  (list) ;; Simplified - would need more complex implementation for full functionality
)

;; Check voting eligibility
(define-read-only (can-vote (user principal))
  (match (map-get? members user)
    member-data (>= (get tokens member-data) MIN-VOTING-TOKENS)
    false
  )
)

