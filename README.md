
# Northgate Youth Mentoring

## Project Overview

This project was developed as part of a Salesforce consulting exercise for Atlas.

The goal is to help Northgate manage youth information, family relationships, program enrollments, mentoring assignments and attendance using Salesforce Nonprofit Cloud.

## Solution

The solution combines standard Salesforce features with custom development:

- **Program Management:** configuration of One-to-One Mentoring and Saturday Study Hall.
- **Data Migration:** import of participants, enrollments and mentoring assignments using Data Loader.
- **Mentor Match:** a custom object to manage relationships between mentors and youth.
- **Salesforce Flow:** validation of mentor eligibility, background checks, duplicate assignments and the maximum of two active matches per mentor.
- **Apex Scripts:** automated creation of demonstration meetings and attendance records.
- **Youth Summary LWC:** a read-only component displaying family information, program enrollments, current mentor, recent meetings and Study Hall attendance.
- **Security:** restricted access to sensitive participant information.

## Implementation Approach

I started with manual configuration to understand Salesforce Nonprofit Cloud and its standard data model. I then moved to development and automation using Salesforce CLI and Visual Studio Code.

Claude Code was used as an AI development assistant.

## Technologies

Salesforce Nonprofit Cloud, Data Loader, SOQL, Apex, Salesforce Flow, Lightning Web Components, Custom Metadata and Salesforce CLI.

## Project Structure

| Directory | Content |
|---|---|
| `force-app/` | Salesforce metadata, Apex, LWC and Flow |
| `scripts/` | Automation scripts and SOQL queries |
| `manifest/` | Deployment configuration |
| `docs/` | Technical documentation |

## Deployment

The project requires a Salesforce organization with Nonprofit Cloud enabled and the necessary program configuration and source data.

Connect to the organization:

```bash
sf org login web --alias Northgate --set-default
```

Deploy the Youth Summary after verifying its dependencies:

```bash
sf project deploy start --manifest manifest/youth-summary.xml --target-org Northgate
```

## Testing

The documented test results include:

- 8 successful Apex controller tests with 100% controller coverage.
- 7 successful Flow tests.
- 3 successful security tests.

The demonstration scripts were also tested for repeatability without creating duplicate records.

## Assumptions and Limitations

- Yassine and Yasin Amrani are potential duplicates and remain separate until client confirmation.
- The two Sara Cohen records represent different individuals.
- Historical data inconsistencies were preserved and documented.
- School term dates are configurable working assumptions.
- Mentoring and attendance demonstration records are synthetic.
- Mentor capacity validation requires further improvement for simultaneous bulk operations.
- Security validation with a dedicated volunteer account remains pending.

## Future Improvements

Confirm outstanding business questions, complete volunteer access validation, strengthen mentoring rules and implement funder reporting.

## Author

Soukaina Sabbar  
Salesforce Consulting Exercise — Atlas
````
