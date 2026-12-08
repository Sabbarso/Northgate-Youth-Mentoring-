import { LightningElement, api, wire } from 'lwc';
import { refreshApex } from '@salesforce/apex';
import getSummary from '@salesforce/apex/YouthSummaryController.getSummary';

// Transforme '2026-12-05' en 'Dec 5, 2026', toujours en anglais.
// UTC évite un décalage d'un jour selon le fuseau horaire de l'utilisateur.
function formatDate(value) {
    return value
        ? new Date(value).toLocaleDateString('en-US', {
              year: 'numeric',
              month: 'short',
              day: 'numeric',
              timeZone: 'UTC'
          })
        : '';
}

export default class YouthSummary extends LightningElement {
    // Rempli automatiquement par Salesforce avec l'Id de la fiche ouverte
    @api recordId;

    summary;
    errorMessage;
    isLoading = true;
    wiredResult; // conservé pour le bouton Refresh

    // Appelle Apex dès que recordId est connu, puis à chaque changement de fiche
    @wire(getSummary, { accountId: '$recordId' })
    handleSummary(result) {
        this.wiredResult = result;
        this.summary = result.data;
        this.errorMessage = result.error
            ? result.error.body?.message || 'The summary could not be loaded.'
            : undefined;
        // Ni données ni erreur : la réponse n'est pas encore arrivée
        this.isLoading = !result.data && !result.error;
    }

    // Relit les données, par exemple après l'ajout d'une rencontre
    async handleRefresh() {
        this.isLoading = true;
        try {
            await refreshApex(this.wiredResult);
        } catch (error) {
            this.errorMessage = 'The summary could not be refreshed.';
        } finally {
            this.isLoading = false;
        }
    }

    // ---------- Petites aides pour l'affichage ----------

    get householdNames() {
        return this.summary.households.join(', ');
    }

    get hasGuardians() {
        return this.summary.guardians.length > 0;
    }

    get hasEnrollments() {
        return this.summary.enrollments.length > 0;
    }

    get enrollments() {
        return this.summary.enrollments.map((enrollment) => ({
            ...enrollment,
            dateLabel: enrollment.status === 'Waitlisted' ? 'Waiting since' : 'Started',
            startDateText: formatDate(enrollment.startDate)
        }));
    }

    get hasMeetings() {
        return this.summary.meetings.length > 0;
    }

    get meetings() {
        return this.summary.meetings.map((meeting) => ({
            ...meeting,
            dateText: formatDate(meeting.meetingDate)
        }));
    }

    get lastMeetingText() {
        return formatDate(this.summary.lastMeetingDate);
    }

    get lastAttendanceText() {
        return formatDate(this.summary.lastAttendanceDate);
    }

    get inactivityMessage() {
        return this.hasMeetings
            ? 'No mentor meeting in the last 3 weeks'
            : 'No mentor meeting recorded';
    }
}
