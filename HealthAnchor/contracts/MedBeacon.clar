;; HealthGuardian - Secure Healthcare Records Management System
;; A decentralized patient records solution built on Stacks blockchain

;; Constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_UNAUTHORIZED (err u100))
(define-constant ERR_RECORD_NOT_FOUND (err u101))
(define-constant ERR_RECORD_ALREADY_EXISTS (err u102))
(define-constant ERR_INVALID_PARAMS (err u103))
(define-constant ERR_PATIENT_FILE_NOT_FOUND (err u104))
(define-constant ERR_INSUFFICIENT_PERMISSIONS (err u105))
(define-constant ERR_FILE_SEALED (err u106))
(define-constant ERR_INVALID_SIGNATURE (err u107))

;; Data structures
(define-map patient-files 
    { file-id: uint } 
    { 
        patient: principal,
        diagnosis: (string-ascii 64),
        created-at: uint,
        is-sealed: bool,
        consultation-count: uint
    }
)

(define-map medical-records
    { file-id: uint, record-id: (string-ascii 32) }
    {
        record-hash: (buff 32),
        notes: (string-ascii 256),
        created-at: uint,
        last-accessed: uint,
        confidentiality-level: uint
    }
)

(define-map practitioner-access
    { file-id: uint, practitioner: principal }
    { 
        access-level: uint,
        granted-at: uint,
        granted-by: principal
    }
)

(define-map patient-files-list
    { patient: principal }
    { file-ids: (list 100 uint) }
)

;; Data variables
(define-data-var next-file-id uint u1)
(define-data-var system-maintenance bool false)

;; Access levels
(define-constant ACCESS_VIEW u1)
(define-constant ACCESS_UPDATE u2)
(define-constant ACCESS_FULL u3)

;; Private functions
(define-private (is-contract-owner)
    (is-eq tx-sender CONTRACT_OWNER)
)

(define-private (is-patient (file-id uint))
    (match (map-get? patient-files { file-id: file-id })
        file-data (is-eq tx-sender (get patient file-data))
        false
    )
)

(define-private (has-practitioner-access (file-id uint) (practitioner principal) (required-level uint))
    (or 
        (is-patient file-id)
        (match (map-get? practitioner-access { file-id: file-id, practitioner: practitioner })
            access-data (>= (get access-level access-data) required-level)
            false
        )
    )
)

(define-private (is-file-sealed (file-id uint))
    (match (map-get? patient-files { file-id: file-id })
        file-data (get is-sealed file-data)
        true
    )
)

(define-private (increment-consultation-count (file-id uint))
    (match (map-get? patient-files { file-id: file-id })
        file-data 
        (map-set patient-files 
            { file-id: file-id }
            (merge file-data { consultation-count: (+ (get consultation-count file-data) u1) })
        )
        false
    )
)

(define-private (add-file-to-patient-list (patient principal) (file-id uint))
    (let ((current-files (default-to { file-ids: (list) } (map-get? patient-files-list { patient: patient }))))
        (map-set patient-files-list
            { patient: patient }
            { file-ids: (unwrap-panic (as-max-len? (append (get file-ids current-files) file-id) u100)) }
        )
    )
)

;; Validation functions
(define-private (validate-record-hash (record-hash (buff 32)))
    (> (len record-hash) u0)
)

(define-private (validate-notes (notes (string-ascii 256)))
    true ;; Notes can be empty, just needs to be valid string-ascii
)

(define-private (validate-record-id (record-id (string-ascii 32)))
    (> (len record-id) u0)
)

(define-private (validate-practitioner (practitioner principal))
    (not (is-eq practitioner tx-sender))
)

;; Public functions

;; Create a new patient file
(define-public (create-patient-file (diagnosis (string-ascii 64)))
    (let ((file-id (var-get next-file-id)))
        (asserts! (not (var-get system-maintenance)) ERR_UNAUTHORIZED)
        (asserts! (> (len diagnosis) u0) ERR_INVALID_PARAMS)
        
        (map-set patient-files
            { file-id: file-id }
            {
                patient: tx-sender,
                diagnosis: diagnosis,
                created-at: block-height,
                is-sealed: false,
                consultation-count: u0
            }
        )
        
        (add-file-to-patient-list tx-sender file-id)
        (var-set next-file-id (+ file-id u1))
        
        (ok file-id)
    )
)

;; Add a medical record
(define-public (add-medical-record 
    (file-id uint) 
    (record-id (string-ascii 32)) 
    (record-hash (buff 32))
    (notes (string-ascii 256))
    (confidentiality-level uint)
)
    (begin
        (asserts! (not (var-get system-maintenance)) ERR_UNAUTHORIZED)
        (asserts! (has-practitioner-access file-id tx-sender ACCESS_UPDATE) ERR_INSUFFICIENT_PERMISSIONS)
        (asserts! (not (is-file-sealed file-id)) ERR_FILE_SEALED)
        
        ;; Validate input parameters
        (asserts! (validate-record-id record-id) ERR_INVALID_PARAMS)
        (asserts! (validate-record-hash record-hash) ERR_INVALID_PARAMS)
        (asserts! (validate-notes notes) ERR_INVALID_PARAMS)
        (asserts! (<= confidentiality-level u3) ERR_INVALID_PARAMS)
        
        ;; Check if record already exists
        (asserts! (is-none (map-get? medical-records { file-id: file-id, record-id: record-id })) ERR_RECORD_ALREADY_EXISTS)
        
        (map-set medical-records
            { file-id: file-id, record-id: record-id }
            {
                record-hash: record-hash,
                notes: notes,
                created-at: block-height,
                last-accessed: block-height,
                confidentiality-level: confidentiality-level
            }
        )
        
        (increment-consultation-count file-id)
        (ok true)
    )
)

;; View a medical record
(define-public (view-medical-record (file-id uint) (record-id (string-ascii 32)))
    (begin
        (asserts! (not (var-get system-maintenance)) ERR_UNAUTHORIZED)
        (asserts! (has-practitioner-access file-id tx-sender ACCESS_VIEW) ERR_INSUFFICIENT_PERMISSIONS)
        (asserts! (not (is-file-sealed file-id)) ERR_FILE_SEALED)
        
        ;; Validate record-id
        (asserts! (validate-record-id record-id) ERR_INVALID_PARAMS)
        
        (match (map-get? medical-records { file-id: file-id, record-id: record-id })
            record-data
            (begin
                (map-set medical-records
                    { file-id: file-id, record-id: record-id }
                    (merge record-data { last-accessed: block-height })
                )
                (increment-consultation-count file-id)
                (ok record-data)
            )
            ERR_RECORD_NOT_FOUND
        )
    )
)

;; Update record notes
(define-public (update-record-notes 
    (file-id uint) 
    (record-id (string-ascii 32))
    (new-notes (string-ascii 256))
)
    (begin
        (asserts! (not (var-get system-maintenance)) ERR_UNAUTHORIZED)
        (asserts! (has-practitioner-access file-id tx-sender ACCESS_UPDATE) ERR_INSUFFICIENT_PERMISSIONS)
        (asserts! (not (is-file-sealed file-id)) ERR_FILE_SEALED)
        
        ;; Validate inputs
        (asserts! (validate-record-id record-id) ERR_INVALID_PARAMS)
        (asserts! (validate-notes new-notes) ERR_INVALID_PARAMS)
        
        (match (map-get? medical-records { file-id: file-id, record-id: record-id })
            record-data
            (begin
                (map-set medical-records
                    { file-id: file-id, record-id: record-id }
                    (merge record-data { 
                        notes: new-notes,
                        last-accessed: block-height 
                    })
                )
                (ok true)
            )
            ERR_RECORD_NOT_FOUND
        )
    )
)

;; Delete a medical record
(define-public (delete-medical-record (file-id uint) (record-id (string-ascii 32)))
    (begin
        (asserts! (not (var-get system-maintenance)) ERR_UNAUTHORIZED)
        (asserts! (has-practitioner-access file-id tx-sender ACCESS_FULL) ERR_INSUFFICIENT_PERMISSIONS)
        (asserts! (not (is-file-sealed file-id)) ERR_FILE_SEALED)
        
        ;; Validate record-id
        (asserts! (validate-record-id record-id) ERR_INVALID_PARAMS)
        
        (asserts! (is-some (map-get? medical-records { file-id: file-id, record-id: record-id })) ERR_RECORD_NOT_FOUND)
        
        (map-delete medical-records { file-id: file-id, record-id: record-id })
        (ok true)
    )
)

;; Grant practitioner access
(define-public (grant-practitioner-access 
    (file-id uint) 
    (practitioner principal) 
    (access-level uint)
)
    (begin
        (asserts! (not (var-get system-maintenance)) ERR_UNAUTHORIZED)
        (asserts! (is-patient file-id) ERR_INSUFFICIENT_PERMISSIONS)
        (asserts! (<= access-level ACCESS_FULL) ERR_INVALID_PARAMS)
        (asserts! (not (is-eq practitioner tx-sender)) ERR_INVALID_PARAMS)
        
        (map-set practitioner-access
            { file-id: file-id, practitioner: practitioner }
            {
                access-level: access-level,
                granted-at: block-height,
                granted-by: tx-sender
            }
        )
        
        (add-file-to-patient-list practitioner file-id)
        (ok true)
    )
)

;; Revoke practitioner access
(define-public (revoke-practitioner-access (file-id uint) (practitioner principal))
    (begin
        (asserts! (not (var-get system-maintenance)) ERR_UNAUTHORIZED)
        (asserts! (is-patient file-id) ERR_INSUFFICIENT_PERMISSIONS)
        
        ;; Validate practitioner input
        (asserts! (not (is-eq practitioner tx-sender)) ERR_INVALID_PARAMS)
        
        (map-delete practitioner-access { file-id: file-id, practitioner: practitioner })
        (ok true)
    )
)

;; Seal/unseal a patient file
(define-public (set-file-seal (file-id uint) (sealed bool))
    (begin
        (asserts! (not (var-get system-maintenance)) ERR_UNAUTHORIZED)
        (asserts! (has-practitioner-access file-id tx-sender ACCESS_FULL) ERR_INSUFFICIENT_PERMISSIONS)
        
        (match (map-get? patient-files { file-id: file-id })
            file-data
            (begin
                (map-set patient-files
                    { file-id: file-id }
                    (merge file-data { is-sealed: sealed })
                )
                (ok true)
            )
            ERR_PATIENT_FILE_NOT_FOUND
        )
    )
)

;; Transfer patient file ownership
(define-public (transfer-file-ownership (file-id uint) (new-patient principal))
    (begin
        (asserts! (not (var-get system-maintenance)) ERR_UNAUTHORIZED)
        (asserts! (is-patient file-id) ERR_INSUFFICIENT_PERMISSIONS)
        (asserts! (not (is-eq new-patient tx-sender)) ERR_INVALID_PARAMS)
        
        (match (map-get? patient-files { file-id: file-id })
            file-data
            (begin
                (map-set patient-files
                    { file-id: file-id }
                    (merge file-data { patient: new-patient })
                )
                (add-file-to-patient-list new-patient file-id)
                (ok true)
            )
            ERR_PATIENT_FILE_NOT_FOUND
        )
    )
)

;; System maintenance mode (contract owner only)
(define-public (toggle-maintenance (maintenance bool))
    (begin
        (asserts! (is-contract-owner) ERR_UNAUTHORIZED)
        (var-set system-maintenance maintenance)
        (ok true)
    )
)

;; Read-only functions

;; Get patient file information
(define-read-only (get-patient-file-info (file-id uint))
    (map-get? patient-files { file-id: file-id })
)

;; Get practitioner access rights
(define-read-only (get-practitioner-access (file-id uint) (practitioner principal))
    (map-get? practitioner-access { file-id: file-id, practitioner: practitioner })
)

;; Get patient's files
(define-read-only (get-patient-files (patient principal))
    (map-get? patient-files-list { patient: patient })
)

;; Check if record exists
(define-read-only (record-exists (file-id uint) (record-id (string-ascii 32)))
    (is-some (map-get? medical-records { file-id: file-id, record-id: record-id }))
)

;; Get next file ID
(define-read-only (get-next-file-id)
    (var-get next-file-id)
)

;; Check if system is under maintenance
(define-read-only (is-system-maintenance)
    (var-get system-maintenance)
)