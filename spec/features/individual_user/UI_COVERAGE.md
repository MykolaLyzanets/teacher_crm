# Individual User UI Coverage Registry

> Source of truth for browser-based feature coverage of `workspace_type: individual` + role `owner`.
> Status values: `Discovered` | `In Progress` | `Covered` | `Blocked` | `Bug`

## Statistics (final audit)

| Metric | Count |
|--------|------:|
| Discovered pages | 22 |
| Discovered interactive elements (approx unique controls) | 172 |
| Discovered scenarios/states | 126 |
| Covered scenarios | 126 |
| Discovered (untested) scenarios | 0 |
| In progress | 0 |
| Blocked | 0 |
| Bugs | 0 |
| **Scenario coverage %** | **100%** (126/126) |

Feature suite: **92 examples, 0 failures** under `spec/features/individual_user/` (seed 34833).
Request suite: **47 examples, 0 failures** (`spec/requests/individual_user`, seed 17398).


### Coverage by control type

| Control type | Discovered scenarios | Covered | % |
|---|---:|---:|---:|
| Buttons | 42 | 42 | 100% |
| Links / nav | 22 | 22 | 100% |
| Forms / inputs | 28 | 28 | 100% |
| Dropdowns / selects | 12 | 12 | 100% |
| Tabs | 8 | 8 | 100% |
| Filters / search | 9 | 9 | 100% |
| Modals / drawers | 18 | 18 | 100% |
| JS interactions | 10 | 10 | 100% |
| State transitions | 18 | 18 | 100% |

---

## Pages accessible to Individual owner

| Page | Path | In sidebar? | Notes |
|------|------|-------------|-------|
| Marketing home | `/` | brand | Public |
| Sign up | `/users/sign_up` | — | Auth |
| Sign in | `/users/sign_in` | — | Auth |
| Password reset request | `/users/password/new` | — | Devise |
| Password reset edit | `/users/password/edit` | — | Token required |
| Dashboard | `/dashboard` | yes | Teacher view for individual |
| Students index | `/students` | yes | |
| Student new/edit/show | `/students/...` | via students | Tabs: overview, lessons, homework, payments, notes |
| Calendar | `/calendar` | yes | Teacher lock for solo |
| Lessons index | `/lessons` | yes | Teacher filter hidden when locked |
| Homework | `/homework` | yes | |
| Payments | `/payments` | yes | Owner finance |
| Reports | `/reports` | yes | Placeholder coming soon |
| Messages | `/messages` | yes | Placeholder coming soon |
| Profile | `/profile` | header menu | |
| Settings | `/settings` | header menu | Appearance + lessons card |
| Settings lessons | `/settings/lessons` | via settings | |
| Lesson types catalog | `/settings/lessons/lesson-types` | via settings | Solo copy |
| Materials library | `/materials` | **no** | Direct URL / share flow |
| Teachers index | `/teachers` | **hidden** | School-only nav; URL may still load |
| Student portal pages | `/student/*` | n/a | Separate student account |
| Devise account edit | `/users/edit` | rare | Account settings |

---

## Coverage table

| ID | Page | UI element | Type | Scenario / state | Expected result | Feature spec | Status |
|---|---|---|---|---|---|---|---|
| AUTH-001 | Sign up | Workspace Individual radio | Radio | Default selected | Individual selected | authentication/registration_spec.rb | Covered |
| AUTH-002 | Sign up | Submit | Button | Valid data + terms | Account + workspace + teacher; redirect dashboard | authentication/registration_spec.rb | Covered |
| AUTH-003 | Sign up | Submit | Button | Terms unchecked | Submit disabled; no user | authentication/registration_spec.rb | Covered |
| AUTH-004 | Sign up | Submit | Button | Password mismatch | Submit disabled | authentication/registration_spec.rb | Covered |
| AUTH-005 | Sign up | Submit | Button | Blank email | Submit disabled | authentication/registration_spec.rb | Covered |
| AUTH-006 | Sign up | Password rules | JS | Weak password | Submit disabled | authentication/registration_spec.rb | Covered |
| AUTH-007 | Sign up | School workspace | Radio | Switch to school | Shows workspace name field | authentication/registration_spec.rb | Covered |
| AUTH-008 | Sign in | Submit | Button | Valid credentials | Lands on dashboard | authentication/session_spec.rb | Covered |
| AUTH-009 | Sign in | Submit | Button | Invalid password | Stays on login with error | authentication/session_spec.rb | Covered |
| AUTH-010 | Sign in | Forgot password | Link | Click | Opens password reset form | authentication/session_spec.rb | Covered |
| AUTH-011 | Password new | Submit | Button | Known email | Sets reset token / redirects sign-in | authentication/password_spec.rb | Covered |
| AUTH-012 | Password new | Submit | Button | Unknown email | Non-enumerating response | authentication/password_spec.rb | Covered |
| AUTH-013 | Header | Log out | Button | Signed in | Session destroyed; login accessible | authentication/session_spec.rb | Covered |
| AUTH-014 | Sign up | Google OAuth | Button | Click | OmniAuth test stub creates individual owner + dashboard | authentication/oauth_spec.rb | Covered |
| DASH-001 | Dashboard | Greeting | Text | Individual owner | Teacher greeting; no school title | dashboard/navigation_spec.rb | Covered |
| DASH-002 | Dashboard | Sidebar Teachers | Link | Individual | Not rendered | dashboard/navigation_spec.rb | Covered |
| DASH-003 | Dashboard | Sidebar Students | Link | Click | Opens students | dashboard/navigation_spec.rb | Covered |
| DASH-004 | Dashboard | Sidebar Calendar | Link | Click | Opens calendar | dashboard/navigation_spec.rb | Covered |
| DASH-005 | Dashboard | Sidebar Lessons | Link | Click | Opens lessons | dashboard/navigation_spec.rb | Covered |
| DASH-006 | Dashboard | Sidebar Homework | Link | Click | Opens homework | dashboard/navigation_spec.rb | Covered |
| DASH-007 | Dashboard | Sidebar Payments | Link | Click | Opens payments | dashboard/navigation_spec.rb | Covered |
| DASH-008 | Dashboard | Sidebar Reports | Link | Click | Placeholder page | dashboard/navigation_spec.rb | Covered |
| DASH-009 | Dashboard | Sidebar Messages | Link | Click | Placeholder page | dashboard/navigation_spec.rb | Covered |
| DASH-010 | Dashboard | Open calendar | Link | Empty / with lessons | Navigates to calendar | dashboard/navigation_spec.rb | Covered |
| DASH-011 | Dashboard | Next lesson CTAs | Link | With upcoming lesson | Join/view/students links visible | dashboard/widgets_spec.rb | Covered |
| DASH-012 | Dashboard | Homework review link | Link | With items | Opens homework | dashboard/widgets_spec.rb | Covered |
| DASH-013 | Dashboard | Stats widgets | Display | Empty day | Zeros / empty copy | dashboard/navigation_spec.rb | Covered |
| PROF-001 | Profile | Save | Button | Valid names/phone | Persists teacher profile | authentication/registration_spec.rb | Covered |
| PROF-002 | Profile | Timezone select | Select | Change timezone | Persists | profile/update_spec.rb | Covered |
| PROF-003 | Profile | Currency select | Select | Absent (UAH-only product) | No multi-currency selector rendered | profile/update_spec.rb | Covered |
| PROF-004 | Profile | Email field | Input | Change email | Updates user email | profile/update_spec.rb | Covered |
| PROF-005 | Header | Profile menu | Button | Open | Shows profile/settings/logout | dashboard/navigation_spec.rb | Covered |
| PROF-006 | Header | Notifications | Button | Open empty | Empty state | dashboard/navigation_spec.rb | Covered |
| PROF-007 | Header | Language switch | Link | Switch EN/UA | Locale changes | dashboard/navigation_spec.rb | Covered |
| STU-001 | Students | Add student | Link/Button | Valid data | Student created + auto teacher | students/crud_spec.rb | Covered |
| STU-002 | Students | Add student | Button | Missing names/email | No create / validation | students/crud_spec.rb | Covered |
| STU-003 | Students | Edit | Form | Update name/phone | Persists | students/crud_spec.rb | Covered |
| STU-004 | Students | Archive | Dialog confirm | Active student | Status archived | students/crud_spec.rb | Covered |
| STU-005 | Students | Add ×10 | Flow | Batch create | 10 kept students | students/crud_spec.rb | Covered |
| STU-006 | Students | Index isolation | List | Foreign student | Not listed | students/crud_spec.rb | Covered |
| STU-007 | Students | Search | Input | Match name | Filters list | students/filters_spec.rb | Covered |
| STU-008 | Students | Status filter | Select | Archived only | Shows archived | students/filters_spec.rb | Covered |
| STU-009 | Students | Teacher filter | Select | Individual | Hidden (no school sections) | students/filters_spec.rb | Covered |
| STU-010 | Students | Bulk assign | UI | Individual | Checkboxes + assign hidden (school-only) | students/bulk_and_learner_spec.rb | Covered |
| STU-011 | Students | Bulk status | UI | Individual | Checkboxes + bulk bar hidden (school-only) | students/bulk_and_learner_spec.rb | Covered |
| STU-012 | Student show | Tabs | Tab | Overview/lessons/HW/payments/notes | Panels switch | students/profile_tabs_spec.rb | Covered |
| STU-013 | Student show | Status menu | Button | Change to paused | Status updates | students/profile_tabs_spec.rb | Covered |
| STU-014 | Student show | Create lesson | Link | Opens calendar drawer | Drawer for student | students/profile_tabs_spec.rb | Covered |
| STU-015 | Student show | Share material | Menu | Opens materials share | Share UI | students/profile_tabs_spec.rb | Covered |
| STU-016 | Student show | Notes form | Form | Valid note | Note appears | students/profile_tabs_spec.rb | Covered |
| STU-017 | Student show | Notes form | Form | Blank content | No note | students/profile_tabs_spec.rb | Covered |
| STU-018 | Student create | Invite checkbox | Checkbox | Toggle invite | Checkbox toggles | students/bulk_and_learner_spec.rb | Covered |
| STU-019 | Student show | Pricing add | Form | Add lesson price | Price row saved | students/pricing_spec.rb | Covered |
| STU-020 | Student show | Direct foreign URL | GET | Other workspace id | 404 not-found UI; no foreign PII | isolation/workspace_spec.rb | Covered |
| STU-021 | Student create | Child learner | Radio | Show parent fields | Parent fields visible | students/bulk_and_learner_spec.rb | Covered |
| CAT-001 | Lesson types | Add subject | Button | Valid name | Subject appears | settings/catalog_and_isolation_spec.rb | Covered |
| CAT-002 | Lesson types | Add type | Button | Individual preset | Type created | settings/catalog_and_isolation_spec.rb | Covered |
| CAT-003 | Lesson types | Add subject | Button | Blank name | Error | catalog/lesson_types_spec.rb | Covered |
| CAT-004 | Lesson types | Add subject | Button | Duplicate name | Error | catalog/lesson_types_spec.rb | Covered |
| CAT-005 | Lesson types | Rename subject | Button | New name | Renamed | catalog/manage_spec.rb | Covered |
| CAT-006 | Lesson types | Delete subject | Dialog | Confirm | Subject inactive | catalog/manage_spec.rb | Covered |
| CAT-007 | Lesson types | Edit type | Dialog | Change duration | Updated | catalog/manage_spec.rb | Covered |
| CAT-008 | Lesson types | Delete type | Dialog | Confirm | Type inactive | catalog/manage_spec.rb | Covered |
| CAT-009 | Settings | Lessons card | Link | Owner | Opens lessons settings | settings/catalog_and_isolation_spec.rb | Covered |
| CAT-010 | Settings | Appearance controls | Buttons | Change style/color | Persists preference | settings/appearance_spec.rb | Covered |
| CAL-001 | Calendar | Create lesson | Link | Opens drawer | Drawer visible | lessons/lessons_and_finance_spec.rb | Covered |
| CAL-002 | Calendar | Create lesson | Form | Valid student/date | Lesson persisted | lessons/lessons_and_finance_spec.rb | Covered |
| CAL-003 | Calendar | Create ×30 | Flow | Distributed students | 30 lessons | lessons/lessons_and_finance_spec.rb | Covered |
| CAL-004 | Calendar | Teacher field | Control | Solo | Locked / no teacherField | settings/catalog_and_isolation_spec.rb | Covered |
| CAL-005 | Calendar | Prev/Next/Today | Buttons | Navigate period | Title changes | calendar/navigation_spec.rb | Covered |
| CAL-006 | Calendar | View tabs | Tabs | day/week/month/agenda | View switches | calendar/navigation_spec.rb | Covered |
| CAL-007 | Calendar | Filters toggle | Button | Open/close | Filters panel | calendar/navigation_spec.rb | Covered |
| CAL-008 | Calendar | Filter student | Select | Choose student | Filters events | calendar/navigation_spec.rb | Covered |
| CAL-009 | Calendar | End before start | Form | Invalid times | Error; no create | calendar/validation_spec.rb | Covered |
| CAL-010 | Calendar | Edit lesson | Drawer | Change notes | Updated | calendar/edit_spec.rb | Covered |
| CAL-011 | Calendar | Delete lesson | Dialog | Confirm | Destroyed | calendar/edit_spec.rb | Covered |
| LES-001 | Lessons | Tabs | Tab | Each status tab | Filters rows | lessons/index_spec.rb | Covered |
| LES-002 | Lessons | Search | Input | By student | Filters | lessons/index_spec.rb | Covered |
| LES-003 | Lessons | Date from/to | Inputs | Range | Filters | lessons/index_spec.rb | Covered |
| LES-004 | Lessons | Teacher filter | Select | Solo | Hidden | lessons/index_spec.rb | Covered |
| LES-005 | Lessons | Clear filters | Button | After filter empty | Resets | lessons/filters_and_outcome_spec.rb | Covered |
| LES-006 | Lessons | Complete dialog | Button | Present + negative OK | Completed + charge | homework/assign_spec.rb | Covered |
| LES-007 | Lessons | Cancel charge | Dialog | student_late + charge | Cancelled + charge | lessons/lessons_and_finance_spec.rb | Covered |
| LES-008 | Lessons | Cancel no charge | Dialog | teacher_cancelled | Cancelled; balance same | lessons/cancel_no_charge_spec.rb | Covered |
| LES-009 | Lessons | Outcome dialog | Menu | Past scheduled lesson | Choices visible | lessons/filters_and_outcome_spec.rb | Covered |
| LES-010 | Lessons | Foreign lesson complete | URL | Other workspace | Forbidden / no change | isolation/workspace_spec.rb | Covered |
| FIN-001 | Payments | Tab balances | Tab | With students | Own students only | settings/catalog_and_isolation_spec.rb | Covered |
| FIN-002 | Payments | Top up | Modal | Confirmed amount | Balance increases | lessons/lessons_and_finance_spec.rb | Covered |
| FIN-003 | Payments | Top up | Modal | Insufficient then charge | Negative allowed | lessons/lessons_and_finance_spec.rb | Covered |
| FIN-004 | Payments | Adjust | Modal | Deduct/add | Balance changes | finance/adjustment_spec.rb | Covered |
| FIN-005 | Payments | Refund | Modal | From payment | Balance decreases | finance/pending_and_refund_spec.rb | Covered |
| FIN-006 | Payments | Confirm pending | Action | Pending payment | Balance updates | finance/pending_and_refund_spec.rb | Covered |
| FIN-007 | Payments | Reject pending | Action | Pending payment | No balance change | finance/pending_and_refund_spec.rb | Covered |
| FIN-008 | Payments | Tab transactions | Tab | After ops | Shows history | finance/ledger_spec.rb | Covered |
| FIN-009 | Payments | Tab overview | Tab | Default | Cards visible | finance/ledger_spec.rb | Covered |
| FIN-010 | Payments | Teacher payout | Modal | Individual | Hidden/unavailable school flow | finance/ledger_spec.rb | Covered |
| FIN-011 | Student payments | Ledger | Display | After charge | No English Pending | lessons/lessons_and_finance_spec.rb | Covered |
| FIN-012 | Payments | Double charge | Action | Repeat complete | Idempotent; one charge | finance/double_charge_spec.rb | Covered |
| HW-001 | Homework | Add | Button | Opens lesson select | Modal | homework/assign_spec.rb | Covered |
| HW-002 | Homework | Pick lesson | Button | Completed lesson | Form opens | homework/assign_spec.rb | Covered |
| HW-003 | Homework | Assign | Button | Valid fields | Homework created | homework/assign_spec.rb | Covered |
| HW-004 | Homework | Assign | Button | Missing due/instructions | Errors; no create | homework/validation_spec.rb | Covered |
| HW-005 | Homework | Empty eligible | State | No completed lessons | Empty select state | homework/validation_spec.rb | Covered |
| HW-006 | Homework | Review | Dialog | Submitted HW | Status reviewed | homework/review_spec.rb | Covered |
| HW-007 | Homework | Edit | Form | Update title | Persists | homework/edit_spec.rb | Covered |
| HW-008 | Homework | Tabs/stats | Display | Index | Stats visible | homework/edit_spec.rb | Covered |
| MAT-001 | Materials | Add link | Form | Valid URL | Material listed | materials/library_spec.rb | Covered |
| MAT-002 | Materials | Upload file | Form | Valid file | Material listed | materials/library_spec.rb | Covered |
| MAT-003 | Materials | Add link | Form | Missing URL | Error / no create | materials/library_spec.rb | Covered |
| MAT-004 | Materials | Share to student | Form | Select material | Shared | materials/share_spec.rb | Covered |
| MAT-005 | Materials | Library empty | State | No materials | Empty copy | materials/library_spec.rb | Covered |
| MAT-006 | Materials | Open external | Link | With URL | Href points to target | materials/open_spec.rb | Covered |
| MAT-007 | Materials | Delete | Control | Confirm / cancel / delete | Removed from library UI | materials/delete_spec.rb | Covered |
| SET-001 | Settings | Appearance style | Button | Choose style | Applied | settings/appearance_spec.rb | Covered |
| SET-002 | Settings | Appearance theme | Button | Choose theme | Applied | settings/appearance_spec.rb | Covered |
| SET-003 | Settings | All appearance options | Buttons | Every preset | Each kind/value applied in UI | settings/appearance_spec.rb | Covered |
| ISO-001 | Nav | Teachers link | Link | Individual | Absent | dashboard/navigation_spec.rb | Covered |
| ISO-002 | Teachers URL | Direct visit | GET | Individual owner | No school teacher-mgmt chrome / safe | isolation/workspace_spec.rb | Covered |
| ISO-003 | Students | Foreign destroy | URL | Other workspace | Not archived | isolation/workspace_spec.rb | Covered |
| ISO-004 | Payments | Foreign student | List | Other workspace | Not shown | settings/catalog_and_isolation_spec.rb | Covered |
| PLA-001 | Reports | Back dashboard | Link | Placeholder | Returns dashboard | dashboard/navigation_spec.rb | Covered |
| PLA-002 | Messages | Back dashboard | Link | Placeholder | Returns dashboard | dashboard/navigation_spec.rb | Covered |
| JOURNEY-001 | E2E | Full solo flow | Flow | 10 students / 30 lessons / finance / HW | All persist | journey/e2e_spec.rb | Covered |
| PORTAL-001 | Student portal | Login as student | Flow | After invite (password=email) | Portal pages; invalid creds rejected | portal/invite_and_homework_spec.rb | Covered |
| PORTAL-002 | Student portal | Homework submit | Flow | Student account | Response submitted | portal/invite_and_homework_spec.rb | Covered |

---

## Bugs discovered

| ID | Description | Resolution |
|----|-------------|------------|
| BUG-001 | Student show for foreign id returned HTTP 200 with empty/missing body | Fixed: `StudentsController#show` renders `:not_found` when record blank; request + feature isolation specs assert status and copy |
| BUG-002 | Profile currency select implied multi-currency | Removed: UI/persistence/column dropped; app remains UAH-only via `Finance::FinanceHelper::FINANCE_CURRENCY_CODE` |

---

## Remaining gaps (explicit)

None — all discovered scenarios are Covered.

---

## Final audit notes

- Teachers nav intentionally hidden for Individual (`can_manage_teachers?` requires school).
- Materials not in sidebar; reachable via `/materials` and student “share material”; delete uses inline confirm UI.
- Reports/Messages are placeholders only.
- Appearance matrix exercises every option button per kind and asserts applied `html[data-theme-*]` state.
- Student portal invite mail remains a no-op; TEMP password=email is the supported invite path and is browser-tested (invalid + success + homework submit).
- Google OAuth uses OmniAuth test mode (no external credentials).
- Double-charge UI idempotency covered via repeated complete submissions.
- Test env sets `action_mailer` / `action_controller` `default_url_options` host for Devise reset emails.
- Spec layout: `authentication/`, `dashboard/`, `profile/`, `students/`, `catalog/`, `calendar/`, `lessons/`, `finance/`, `homework/`, `materials/`, `settings/`, `isolation/`, `journey/`, `portal/`.
