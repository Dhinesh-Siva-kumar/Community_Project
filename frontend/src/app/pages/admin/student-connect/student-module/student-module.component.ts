import { Component, OnInit, ViewEncapsulation, inject, signal } from '@angular/core';
import { ActivatedRoute, Router } from '@angular/router';
import { TranslatePipe } from '@ngx-translate/core';
import { StudentConnectService } from '../../../../core/services/student-connect.service';
import { StudentOverviewTabComponent } from './tabs/overview/student-overview-tab.component';
import { StudentDirectoryTabComponent } from './tabs/directory/student-directory-tab.component';
import { StudentReportsTabComponent } from './tabs/reports/student-reports-tab.component';
import { StudentMasterDataTabComponent } from './tabs/master-data/student-master-data-tab.component';

export type StudentModuleTab = 'overview' | 'directory' | 'reports' | 'master-data';

interface TabDef {
  id: StudentModuleTab;
  label: string;
  icon: string;
}

const TABS: TabDef[] = [
  { id: 'overview',    label: 'admin.students.tabs.overview',   icon: 'bi-speedometer2' },
  { id: 'directory',   label: 'admin.students.tabs.directory',  icon: 'bi-person-lines-fill' },
  { id: 'reports',     label: 'admin.students.tabs.reports',    icon: 'bi-flag' },
  { id: 'master-data', label: 'admin.students.tabs.masterData', icon: 'bi-building' },
];

/**
 * Admin — Student Module. One place to manage the whole Student Connect
 * process: overview stats, the student directory, report moderation and the
 * university / course catalog. Verification itself is a tab on the Approval
 * page (shared queue UX with every other approval flow) — the overview links
 * there.
 *
 * Encapsulation is off so the four tab components share this one stylesheet;
 * every rule is nested under `.sm-page` so nothing leaks outside the page.
 */
@Component({
  selector: 'app-admin-student-module',
  standalone: true,
  imports: [
    TranslatePipe,
    StudentOverviewTabComponent,
    StudentDirectoryTabComponent,
    StudentReportsTabComponent,
    StudentMasterDataTabComponent,
  ],
  templateUrl: './student-module.component.html',
  styleUrls: ['./student-module.component.scss'],
  encapsulation: ViewEncapsulation.None,
})
export class StudentModuleComponent implements OnInit {
  private route = inject(ActivatedRoute);
  private router = inject(Router);
  private studentConnectService = inject(StudentConnectService);

  readonly tabs = TABS;
  activeTab = signal<StudentModuleTab>('overview');

  ngOnInit(): void {
    // The chat-moderation button on the Reports tab reads chatEnabled().
    this.studentConnectService.loadConfig().subscribe({ error: () => {} });

    // Query-param-only navigations reuse this instance, so follow the stream
    // rather than only the snapshot (same reasoning as the Approval page).
    this.route.queryParamMap.subscribe((params) => {
      const tab = params.get('tab') as StudentModuleTab | null;
      if (tab && this.tabs.some((t) => t.id === tab)) this.activeTab.set(tab);
    });
  }

  selectTab(tab: StudentModuleTab): void {
    if (this.activeTab() === tab) return;
    this.activeTab.set(tab);
    this.router.navigate([], { relativeTo: this.route, queryParams: { tab }, replaceUrl: true });
  }
}
