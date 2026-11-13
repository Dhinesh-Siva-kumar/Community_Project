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

  readonly permissions: Permission[] = [
    { label: 'admin.permissions.label.manageUsers',         desc: 'admin.permissions.label.viewCreateEditDelete',    superAdmin: true, admin: true,  user: false },
    { label: 'admin.permissions.label.managePosts',         desc: 'admin.permissions.label.approveRejectDeleteCommunity',      superAdmin: true, admin: true,  user: true  },
    { label: 'admin.permissions.label.manageCommunities',   desc: 'admin.permissions.label.createEditDeleteCommunities',             superAdmin: true, admin: true,  user: true  },
    { label: 'admin.permissions.label.manageBusinesses',    desc: 'admin.permissions.label.createManageBusinessListings',             superAdmin: true, admin: true,  user: true  },
    { label: 'admin.permissions.label.manageEvents',        desc: 'admin.permissions.label.createManagePlatformEvents',               superAdmin: true, admin: true,  user: true  },
    { label: 'admin.permissions.label.manageJobs',          desc: 'admin.permissions.label.postManageJobListings',                    superAdmin: true, admin: true,  user: true  },
    { label: 'admin.permissions.label.blockUsers',          desc: 'admin.permissions.label.blockUnblockUserAccounts',                  superAdmin: true, admin: true,  user: false },
    { label: 'admin.permissions.label.deleteContent',       desc: 'admin.permissions.label.deletePostCommentListing',             superAdmin: true, admin: true,  user: false },
    { label: 'admin.permissions.label.viewReports',         desc: 'admin.permissions.label.viewActReportedContent',                superAdmin: true, admin: true,  user: false },
    { label: 'admin.permissions.label.sendNotifications',   desc: 'admin.permissions.label.broadcastNotificationsUsers',               superAdmin: true, admin: true,  user: false },
    { label: 'admin.permissions.label.accessAdminPanel',   desc: 'admin.permissions.label.accessAdministrativeDashboard',             superAdmin: true, admin: true,  user: false },
    { label: 'admin.permissions.label.manageAdmins',        desc: 'admin.permissions.label.createManageAdminAccounts',                superAdmin: true, admin: false, user: false },
  ];
}
