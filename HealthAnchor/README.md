# HealthGuardian - Secure Healthcare Records Management System

A decentralized patient records solution built on the Stacks blockchain, providing secure management of medical records with role-based access control for healthcare practitioners.

## Overview

HealthGuardian is a smart contract that enables patients to create secure digital files for storing medical record hashes and associated metadata. The system implements a robust permission model allowing patients to grant healthcare practitioners varying levels of access to their medical information.

## Features

- **Patient File Management**: Create and manage secure patient medical files
- **Medical Record Storage**: Store medical record hashes with confidential notes
- **Practitioner Access Control**: Three-tier access system (View, Update, Full)
- **File Sealing**: Ability to seal files to prevent modifications while maintaining integrity
- **Ownership Transfer**: Transfer patient file ownership for continuity of care
- **Consultation Tracking**: Monitor file access patterns and consultation statistics
- **System Maintenance Mode**: Contract-level maintenance functionality for system updates

## Architecture

### Data Structures

**Patient Files**
- file-id: Unique identifier
- patient: Principal address of patient owner
- diagnosis: Initial diagnosis or file description
- created-at: Block height of creation
- is-sealed: Seal status
- consultation-count: Number of consultations/accesses

**Medical Records**
- file-id: Associated patient file identifier
- record-id: Unique record identifier within file
- record-hash: 32-byte hash of the medical record
- notes: Confidential practitioner notes
- created-at: Block height of creation
- last-accessed: Block height of last access
- confidentiality-level: Required access level to view

**Practitioner Access**
- file-id: Associated patient file identifier
- practitioner: Principal address of authorized practitioner
- access-level: Level of access granted
- granted-at: Block height when access was granted
- granted-by: Principal who granted the access

## Access Levels

1. **ACCESS_VIEW (1)**: Read-only access to medical records
2. **ACCESS_UPDATE (2)**: Ability to add records and update notes
3. **ACCESS_FULL (3)**: Complete control including record deletion and file sealing

## Public Functions

### Patient File Operations

**create-patient-file**
```clarity
(define-public (create-patient-file (diagnosis (string-ascii 64))))
```
Creates a new patient file with initial diagnosis. Returns the file ID.

**set-file-seal**
```clarity
(define-public (set-file-seal (file-id uint) (sealed bool)))
```
Seals or unseals a patient file. Requires FULL access. Sealed files cannot be modified.

**transfer-file-ownership**
```clarity
(define-public (transfer-file-ownership (file-id uint) (new-patient principal)))
```
Transfers patient file ownership to another user. Only callable by current patient owner.

### Medical Record Management

**add-medical-record**
```clarity
(define-public (add-medical-record 
    (file-id uint) 
    (record-id (string-ascii 32)) 
    (record-hash (buff 32))
    (notes (string-ascii 256))
    (confidentiality-level uint)))
```
Adds a new medical record to a patient file. Requires UPDATE access.

**view-medical-record**
```clarity
(define-public (view-medical-record (file-id uint) (record-id (string-ascii 32))))
```
Retrieves medical record information. Requires VIEW access.

**update-record-notes**
```clarity
(define-public (update-record-notes 
    (file-id uint) 
    (record-id (string-ascii 32))
    (new-notes (string-ascii 256))))
```
Updates the confidential notes associated with a medical record. Requires UPDATE access.

**delete-medical-record**
```clarity
(define-public (delete-medical-record (file-id uint) (record-id (string-ascii 32))))
```
Permanently deletes a medical record from a patient file. Requires FULL access.

### Access Control

**grant-practitioner-access**
```clarity
(define-public (grant-practitioner-access 
    (file-id uint) 
    (practitioner principal) 
    (access-level uint)))
```
Grants access permissions to a healthcare practitioner for a specific file. Only callable by patient owner.

**revoke-practitioner-access**
```clarity
(define-public (revoke-practitioner-access (file-id uint) (practitioner principal)))
```
Revokes all access permissions from a practitioner. Only callable by patient owner.

### Administrative Functions

**toggle-maintenance**
```clarity
(define-public (toggle-maintenance (maintenance bool)))
```
Activates or deactivates system maintenance mode. Only callable by contract owner.

## Read-Only Functions

**get-patient-file-info**
```clarity
(define-read-only (get-patient-file-info (file-id uint)))
```
Returns complete information about a patient file.

**get-practitioner-access**
```clarity
(define-read-only (get-practitioner-access (file-id uint) (practitioner principal)))
```
Returns access permissions for a specific practitioner and file.

**get-patient-files**
```clarity
(define-read-only (get-patient-files (patient principal)))
```
Returns list of file IDs associated with a patient.

**record-exists**
```clarity
(define-read-only (record-exists (file-id uint) (record-id (string-ascii 32))))
```
Checks if a specific medical record exists in a file.

**get-next-file-id**
```clarity
(define-read-only (get-next-file-id))
```
Returns the next available file ID.

**is-system-maintenance**
```clarity
(define-read-only (is-system-maintenance))
```
Returns the current maintenance status of the system.

## Error Codes

- **ERR_UNAUTHORIZED (100)**: Caller lacks required authorization
- **ERR_RECORD_NOT_FOUND (101)**: Requested medical record does not exist
- **ERR_RECORD_ALREADY_EXISTS (102)**: Record ID already exists in file
- **ERR_INVALID_PARAMS (103)**: Invalid function parameters provided
- **ERR_PATIENT_FILE_NOT_FOUND (104)**: Requested patient file does not exist
- **ERR_INSUFFICIENT_PERMISSIONS (105)**: Caller lacks required permissions
- **ERR_FILE_SEALED (106)**: Operation not allowed on sealed file
- **ERR_INVALID_SIGNATURE (107)**: Signature verification failed

## Security Features

### Input Validation
All user inputs are validated before processing:
- Record IDs must be non-empty
- Record hashes must be non-empty
- Notes format is validated
- Access levels are bounded
- Principal addresses are checked for self-referential operations

### Access Control
- Patients have full control over their files
- Permission checks occur before all sensitive operations
- Sealed files prevent modifications while maintaining read access
- System maintenance mode prevents all operations during emergencies

### Privacy Protection
- Only record hashes are stored on-chain, not actual medical data
- Confidential notes are encrypted before storage (off-chain responsibility)
- Granular access control prevents unauthorized data access
- Audit trail maintains record of all access events

### Audit Trail
- All record access is timestamped
- File consultation counts are maintained
- Access grants are tracked with granter information

## Usage Examples

### Creating a Patient File
```clarity
(contract-call? .healthguardian create-patient-file "Hypertension Management")
;; Returns: (ok u1)
```

### Adding a Medical Record
```clarity
(contract-call? .healthguardian add-medical-record 
    u1 
    "lab-report-2024-001" 
    0xabcdef1234567890abcdef1234567890abcdef1234567890abcdef1234567890
    "Blood pressure elevated, medication adjusted"
    u2)
;; Returns: (ok true)
```

### Granting Practitioner Access
```clarity
(contract-call? .healthguardian grant-practitioner-access 
    u1 
    'ST1PQHQKV0RJXZFY1DGX8MNSNYVE3VGZJSRTPGZGM
    u1)
;; Returns: (ok true)
```

### Viewing a Medical Record
```clarity
(contract-call? .healthguardian view-medical-record u1 "lab-report-2024-001")
;; Returns: (ok {record-hash: ..., notes: ..., ...})
```

### Sealing a Patient File
```clarity
(contract-call? .healthguardian set-file-seal u1 true)
;; Returns: (ok true)
```

## Deployment

1. Deploy the contract to the Stacks blockchain
2. The deploying address becomes the CONTRACT_OWNER
3. Contract starts with maintenance mode disabled
4. First patient file ID will be 1

## Best Practices

1. **Data Storage**: Store only cryptographic hashes of medical records, never plaintext medical data
2. **Encryption**: Encrypt actual medical records off-chain before generating hashes
3. **Access Control**: Grant minimum necessary permissions to practitioners
4. **File Sealing**: Seal files when treatment is complete to preserve record integrity
5. **Regular Audits**: Monitor consultation counts and access patterns
6. **Emergency Procedures**: Contract owner should have maintenance mode procedures for system updates
7. **HIPAA Compliance**: Ensure off-chain systems maintain HIPAA compliance standards

## Healthcare Compliance Considerations

### HIPAA Alignment
While this smart contract provides technical controls for data security and access management, full HIPAA compliance requires:
- Off-chain encryption of Protected Health Information (PHI)
- Business Associate Agreements with relevant parties
- Comprehensive audit logging systems
- Patient consent management processes
- Breach notification procedures

### Data Minimization
- Only store cryptographic hashes on-chain
- Minimize metadata stored in notes field
- Implement off-chain systems for detailed medical records

### Patient Rights
- Patients have complete control over their files
- Access can be granted and revoked at any time
- File ownership can be transferred for continuity of care

## Limitations

- Maximum 100 files per patient tracked in patient-files-list map
- Record IDs limited to 32 characters
- Notes limited to 256 characters
- Diagnosis field limited to 64 characters
- Record hashes must be exactly 32 bytes
- No built-in mechanism for emergency access override

## Integration Guidelines

### Off-Chain Systems
Integrating systems should:
1. Encrypt medical records before hashing
2. Store actual records in secure, HIPAA-compliant databases
3. Use smart contract for access control verification
4. Maintain separate audit logs for compliance
5. Implement user-friendly interfaces for patients and practitioners

### Hash Generation
Recommended approach for record hashing:
```
hash = SHA256(encrypted_medical_record + timestamp + patient_id)
```

## Development

### Testing
Ensure comprehensive testing of:
- Access permission boundaries
- File seal enforcement
- Ownership transfers
- System maintenance mode
- Input validation
- Access control logic
- Consultation counting accuracy

### Security Considerations
- Contract owner has significant control via maintenance mode
- Patients have complete control over their files
- No mechanism to recover lost access permissions
- Record hashes are visible on-chain to all users
- Sealed files cannot be unsealed without proper authorization

## Maintenance and Upgrades

The contract includes a maintenance mode feature that allows the contract owner to temporarily disable all operations for system updates or emergency situations. During maintenance:
- All public functions are disabled
- Read-only functions remain accessible
- No modifications can be made to patient files or records

## Support and Contribution

For issues, questions, or contributions regarding healthcare compliance, security concerns, or technical implementation, please refer to the project repository or contact the development team.


## Disclaimer

This smart contract provides technical infrastructure for healthcare record management but does not constitute medical advice or guarantee regulatory compliance. Users are responsible for ensuring compliance with all applicable healthcare regulations including HIPAA, GDPR, and local data protection laws.