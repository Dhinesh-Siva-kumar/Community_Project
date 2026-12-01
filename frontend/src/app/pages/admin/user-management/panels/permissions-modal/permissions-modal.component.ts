import { Component, Output, EventEmitter, Input } from '@angular/core';
import { CommonModule } from '@angular/common';
import { TranslatePipe } from '@ngx-translate/core';
import { ScrollLockDirective } from '../../../../../shared/directives/scroll-lock.directive';

interface Permission { label: string; desc: string; superAdmin: boolean; admin: boolean; user: boolean; }

@Component({
  selector: 'app-permissions-modal',
  standalone: true,
  imports: [CommonModule, TranslatePipe, ScrollLockDirective],
  templateUrl: './permissions-modal.component.html',
  styleUrls: ['./permissions-modal.component.scss'],
})
export class PermissionsModalComponent {
  @Input() embedded = false;
  @Output() close = new EventEmitter<void>();

  // Mirrors what the backend actually enforces (authorize() on each router and
  // the role-tier checks in users.service.ts). There is no separate
  // "Employee" role: staff accounts are Admins. Keep in sync with the mobile
  // admin_permissions_screen.dart and docs/qa-response.md.
  readonly permissions: Permission[] = [
    { label: 'admin.permissions.label.accessAdminPanel',  desc: 'admin.permissions.label.accessAdministrativeDashboard', superAdmin: true, admin: true,  user: false },
    { label: 'admin.permissions.label.manageUsers',       desc: 'admin.permissions.label.manageMembersDesc',             superAdmin: true, admin: true,  user: false },
    { label: 'admin.permissions.label.blockUsers',        desc: 'admin.permissions.label.blockMembersDesc',              superAdmin: true, admin: true,  user: false },
    { label: 'admin.permissions.label.trustMembers',      desc: 'admin.permissions.label.trustMembersDesc',              superAdmin: true, admin: true,  user: false },
    { label: 'admin.permissions.label.moderateContent',   desc: 'admin.permissions.label.moderateContentDesc',           superAdmin: true, admin: true,  user: false },
    { label: 'admin.permissions.label.viewReports',       desc: 'admin.permissions.label.viewActReportedContent',        superAdmin: true, admin: true,  user: false },
    { label: 'admin.permissions.label.sendNotifications', desc: 'admin.permissions.label.broadcastNotificationsUsers',   superAdmin: true, admin: true,  user: false },
    { label: 'admin.permissions.label.viewAnalytics',     desc: 'admin.permissions.label.viewAnalyticsDesc',             superAdmin: true, admin: true,  user: false },
    { label: 'admin.permissions.label.viewUserHistory',   desc: 'admin.permissions.label.viewUserHistoryDesc',           superAdmin: true, admin: true,  user: false },
    { label: 'admin.permissions.label.viewAuditLog',      desc: 'admin.permissions.label.viewAuditLogDesc',              superAdmin: true, admin: false, user: false },
    { label: 'admin.permissions.label.exportUserData',    desc: 'admin.permissions.label.exportUserDataDesc',            superAdmin: true, admin: false, user: false },
    { label: 'admin.permissions.label.manageAdmins',      desc: 'admin.permissions.label.manageAdminsDesc',              superAdmin: true, admin: false, user: false },
    { label: 'admin.permissions.label.createContent',     desc: 'admin.permissions.label.createContentDesc',             superAdmin: true, admin: true,  user: true  },
  ];

}
