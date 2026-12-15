<!-- SPDX-License-Identifier: GPL-3.0-or-later -->
<!-- Copyright (C) Mag. Thomas Michael Weissel <valueerror@gmail.com> -->

<template>
  <div>
    <!-- Header -->
    <div class="page-header d-flex align-items-center justify-content-between flex-wrap gap-2">
      <div>
        <h1 class="page-title">Benutzerverwaltung</h1>
        <p class="page-subtitle">{{ usersStore.totalUsers }} Benutzer im Tenant</p>
      </div>
      <div class="d-flex gap-2">
        <button class="btn btn-outline-secondary btn-sm" @click="usersStore.fetchUsers()" :disabled="usersStore.loading">
          <i class="bi bi-arrow-clockwise me-1" :class="{ spin: usersStore.loading }"></i>
          Aktualisieren
        </button>
      </div>
    </div>

    <!-- Filters -->
    <div class="content-card mb-3">
      <div class="content-card-body py-2">
        <div class="row g-2 align-items-center">
          <div class="col-md-5">
            <div class="input-group input-group-sm">
              <span class="input-group-text"><i class="bi bi-search"></i></span>
              <input
                v-model="searchQuery"
                type="text"
                class="form-control"
                placeholder="Name, UPN, Abteilung suchen..."
              />
              <button v-if="searchQuery" class="btn btn-outline-secondary" @click="searchQuery = ''">
                <i class="bi bi-x"></i>
              </button>
            </div>
          </div>
          <div class="col-auto">
            <select v-model="filterStatus" class="form-select form-select-sm" style="min-width:130px;">
              <option value="all">Alle Status</option>
              <option value="active">Aktiv</option>
              <option value="inactive">Deaktiviert</option>
            </select>
          </div>
          <div class="col-auto">
            <MultiSelectFilter
              v-model="filterDepts"
              v-model:invert="filterDeptsInvert"
              :options="deptOptions"
              placeholder="Alle Abteilungen"
              searchable
            />
          </div>
          <div class="col-auto">
            <MultiSelectFilter
              v-model="filterLicenseSkus"
              v-model:invert="filterLicenseInvert"
              :options="licenseOptions"
              placeholder="Alle Lizenzen"
              searchable
            />
          </div>
          <div class="col-auto">
            <MultiSelectFilter
              v-model="filterOffices"
              v-model:invert="filterOfficesInvert"
              :options="officeOptions"
              placeholder="Alle Büros"
              searchable
            />
          </div>
          <div class="col-auto ms-auto d-flex align-items-center gap-2">
            <span style="font-size:0.8rem;color:#8b949e;">{{ filteredUsers.length }} Treffer</span>
            <button class="btn btn-outline-secondary btn-sm" :disabled="!filteredUsers.length" @click="exportUsersCsv">
              <i class="bi bi-download me-1"></i> CSV Export
            </button>
          </div>
        </div>
      </div>
    </div>

    <!-- Batch toolbar (2+ selected) -->
    <div
      v-if="!usersStore.loading && usersStore.users.length && selectedUserObjects.length >= 2"
      class="content-card mb-2"
    >
      <div class="content-card-body py-2 px-3 d-flex flex-wrap align-items-center gap-2">
        <span style="font-size:0.875rem;color:#e6edf3;">
          <strong>{{ selectedUserObjects.length }}</strong> ausgewählt
        </span>
        <div class="d-flex flex-wrap gap-1">
          <button type="button" class="btn btn-outline-warning btn-sm" @click="openBatchMfa">
            <i class="bi bi-shield-x me-1"></i>2FA zurücksetzen
          </button>
          <button type="button" class="btn btn-outline-primary btn-sm" @click="openAddToGroupModal">
            <i class="bi bi-people me-1"></i>Zur Gruppe hinzufügen
          </button>
          <button type="button" class="btn btn-outline-primary btn-sm" @click="openBatchSetDept">
            <i class="bi bi-building me-1"></i>Abteilung setzen
          </button>
          <button type="button" class="btn btn-outline-primary btn-sm" @click="openBatchSetOffice">
            <i class="bi bi-door-open me-1"></i>Büro setzen
          </button>
          <button type="button" class="btn btn-outline-primary btn-sm" @click="openBatchSetLicense">
            <i class="bi bi-key me-1"></i>Lizenz zuweisen
          </button>
          <button type="button" class="btn btn-outline-primary btn-sm" @click="copyBatchUpns">
            <i class="bi bi-envelope me-1"></i>UPN kopieren
          </button>
          <button type="button" class="btn btn-outline-danger btn-sm" @click="openBatchDeactivate">
            <i class="bi bi-person-slash me-1"></i>Deaktivieren
          </button>
          <button type="button" class="btn btn-outline-success btn-sm" @click="openBatchActivate">
            <i class="bi bi-person-check me-1"></i>Aktivieren
          </button>
          <button type="button" class="btn btn-outline-danger btn-sm" @click="openBatchDelete">
            <i class="bi bi-trash me-1"></i>Löschen
          </button>
        </div>
        <button type="button" class="btn btn-link btn-sm text-secondary ms-auto p-0" @click="clearSelection">
          Auswahl aufheben
        </button>
      </div>
    </div>

    <!-- Loading State -->
    <div v-if="usersStore.loading" class="text-center py-5">
      <div class="spinner-border" style="color:#58a6ff;" role="status"></div>
      <div style="color:#8b949e;margin-top:1rem;font-size:0.875rem;">
        Benutzerliste wird geladen...
      </div>
    </div>

    <!-- Empty State -->
    <div v-else-if="!usersStore.users.length" class="text-center py-5">
      <i class="bi bi-people" style="font-size:3rem;color:#30363d;"></i>
      <div style="color:#8b949e;margin-top:1rem;">Noch keine Benutzer geladen</div>
      <button class="btn btn-primary btn-sm mt-3" @click="usersStore.fetchUsers()">
        <i class="bi bi-plug me-1"></i> Verbinden &amp; Laden
      </button>
    </div>

    <!-- User Table -->
    <div v-else class="content-card" style="position:relative;">
      <div class="table-ms365-hscroll">
        <table class="table table-ms365">
          <thead>
            <tr>
              <th class="text-center" style="width:36px;">
                <input
                  type="checkbox"
                  class="form-check-input"
                  :checked="allFilteredSelected"
                  :indeterminate.prop="filteredSelectionIndeterminate"
                  title="Alle in der Liste auswählen"
                  @change="toggleSelectAll"
                />
              </th>
              <th @click="setSort('displayName')" style="cursor:pointer;user-select:none;">
                Name <i class="bi" :class="sortIcon('displayName')"></i>
              </th>
              <th @click="setSort('userPrincipalName')" style="cursor:pointer;user-select:none;">
                UPN <i class="bi" :class="sortIcon('userPrincipalName')"></i>
              </th>
              <th @click="setSort('department')" style="cursor:pointer;user-select:none;">
                Abteilung <i class="bi" :class="sortIcon('department')"></i>
              </th>
              <th>Status</th>
              <th @click="setSort('lastActivityDateTime')" style="cursor:pointer;user-select:none;white-space:nowrap;">
                Aktivität <i class="bi" :class="sortIcon('lastActivityDateTime')"></i>
              </th>
              <th>Lizenzen</th>
              <th style="width:160px;">Aktionen</th>
            </tr>
          </thead>
          <tbody>
            <tr v-for="user in paginatedUsers" :key="user.id || user.userPrincipalName">
              <td class="text-center align-middle">
                <input
                  type="checkbox"
                  class="form-check-input"
                  :checked="isUserSelected(user.userPrincipalName)"
                  @change="toggleUserSelected(user.userPrincipalName)"
                />
              </td>
              <td>
                <div class="d-flex align-items-center gap-2">
                  <div class="user-avatar">{{ initials(nameOf(user)) }}</div>
                  <div>
                    <div class="d-flex align-items-center gap-2 flex-wrap">
                      <span style="font-weight:500;">{{ nameOf(user) }}</span>
                      <span
                        v-if="user.officeLocation"
                        style="font-size:0.72rem;color:#58a6ff;background:rgba(88,166,255,0.1);padding:0.05rem 0.4rem;border-radius:4px;white-space:nowrap;"
                      >{{ user.officeLocation }}</span>
                    </div>
                    <div v-if="user.jobTitle" style="font-size:0.73rem;color:#8b949e;">{{ user.jobTitle }}</div>
                  </div>
                </div>
              </td>
              <td>
                <div
                  style="font-family:monospace;font-size:0.8rem;color:#8b949e;white-space:nowrap;"
                  :title="user.userPrincipalName"
                >{{ formatUpnDisplay(user.userPrincipalName) }}</div>
              </td>
              <td>
                <span v-if="user.department" style="font-size:0.82rem;">{{ user.department }}</span>
                <span v-else style="color:#484f58;font-size:0.82rem;">—</span>
              </td>
              <td>
                <span class="badge-active" v-if="user.accountEnabled">Aktiv</span>
                <span class="badge-inactive" v-else>Deaktiviert</span>
              </td>
              <td style="font-size:0.82rem;color:#8b949e;white-space:nowrap;" :title="user.lastActivityDateTime || ''">
                {{ formatUserDateTime(user.lastActivityDateTime) }}
              </td>
              <td>
                <div v-if="user.assignedLicenses?.length">
                  <span v-for="lic in user.assignedLicenses.slice(0, 2)" :key="lic.skuId" class="badge-license">
                    {{ licenseLabel(lic.skuId) }}
                  </span>
                  <span v-if="user.assignedLicenses.length > 2" class="badge-license">+{{ user.assignedLicenses.length - 2 }}</span>
                </div>
                <span v-else style="color:#484f58;font-size:0.78rem;">Keine</span>
              </td>
              <td>
                <div class="d-flex gap-1 flex-nowrap">
                  <button class="btn-action" @click="openEdit(user)" title="Bearbeiten">
                    <i class="bi bi-pencil"></i>
                  </button>
                  <button class="btn-action" @click="openPasswordReset(user)" title="Passwort zurücksetzen">
                    <i class="bi bi-key"></i>
                  </button>
                  <button class="btn-action warning" @click="openMfaReset(user)" title="MFA zurücksetzen">
                    <i class="bi bi-shield-x"></i>
                  </button>
                  <button
                    class="btn-action"
                    :class="user.accountEnabled ? 'danger' : ''"
                    @click="toggleUser(user)"
                    :title="user.accountEnabled ? 'Deaktivieren' : 'Aktivieren'"
                  >
                    <i class="bi" :class="user.accountEnabled ? 'bi-person-slash' : 'bi-person-check'"></i>
                  </button>
                  <button class="btn-action danger" @click="openDelete(user)" title="Löschen">
                    <i class="bi bi-trash"></i>
                  </button>
                </div>
              </td>
            </tr>
          </tbody>
        </table>
      </div>

      <!-- Pagination -->
      <div
        v-if="filteredUsers.length"
        class="d-flex align-items-center justify-content-between flex-wrap gap-2 p-3"
        style="border-top:1px solid var(--sidebar-border);"
      >
        <span style="font-size:0.8rem;color:#8b949e;">Seite {{ currentPage }} von {{ totalPages }}</span>
        <div class="d-flex align-items-center gap-2 flex-wrap">
          <div class="d-flex align-items-center gap-1">
            <span style="font-size:0.8rem;color:#8b949e;">Pro Seite</span>
            <select v-model.number="pageSize" class="form-select form-select-sm" style="width:auto;min-width:4.25rem;">
              <option v-for="n in pageSizeOptions" :key="n" :value="n">{{ n }}</option>
            </select>
          </div>
          <div v-if="totalPages > 1" class="d-flex gap-2">
            <button class="btn btn-outline-secondary btn-sm" :disabled="currentPage <= 1" @click="currentPage--">
              <i class="bi bi-chevron-left"></i>
            </button>
            <button class="btn btn-outline-secondary btn-sm" :disabled="currentPage >= totalPages" @click="currentPage++">
              <i class="bi bi-chevron-right"></i>
            </button>
          </div>
        </div>
      </div>
    </div>

    <!-- Edit User Modal -->
    <div v-if="editModal.show" class="modal d-block" tabindex="-1" style="background:rgba(0,0,0,0.6);">
      <div class="modal-dialog modal-lg">
        <div class="modal-content">
          <div class="modal-header">
            <h5 class="modal-title">
              <i class="bi bi-person-gear me-2" style="color:#58a6ff;"></i>
              Benutzer bearbeiten
            </h5>
            <button type="button" class="btn-close" @click="editModal.show = false"></button>
          </div>
          <div class="modal-body">
            <div
              v-if="editOnPremMastered"
              class="alert mb-3"
              style="background:rgba(210,153,34,0.1);border:1px solid rgba(210,153,34,0.35);color:#d29922;border-radius:6px;font-size:0.85rem;"
            >
              <i class="bi bi-hdd-network me-2"></i>{{ onPremSyncEditHint() }}
            </div>
            <div class="row g-3">
              <div class="col-6">
                <label class="form-label">Vorname</label>
                <input v-model="editForm.givenName" type="text" class="form-control" :disabled="editOnPremMastered" />
              </div>
              <div class="col-6">
                <label class="form-label">Nachname</label>
                <input v-model="editForm.surname" type="text" class="form-control" :disabled="editOnPremMastered" />
              </div>
              <div class="col-12">
                <label class="form-label">Anzeigename</label>
                <input v-model="editForm.displayName" type="text" class="form-control" :disabled="editOnPremMastered" />
              </div>
              <div class="col-6">
                <label class="form-label">Abteilung</label>
                <input v-model="editForm.department" type="text" class="form-control" />
              </div>
              <div class="col-6">
                <label class="form-label">Jobtitel</label>
                <input v-model="editForm.jobTitle" type="text" class="form-control" />
              </div>
              <div class="col-6">
                <label class="form-label">Büro</label>
                <input v-model="editForm.officeLocation" type="text" class="form-control" placeholder="z.B. Raum 101" />
              </div>
              <div class="col-6">
                <label class="form-label">Nutzungsstandort</label>
                <select v-model="editForm.usageLocation" class="form-select">
                  <option value="">— Nicht gesetzt —</option>
                  <option value="AT">AT — Österreich</option>
                  <option value="DE">DE — Deutschland</option>
                  <option value="CH">CH — Schweiz</option>
                  <option value="US">US — USA</option>
                  <option value="GB">GB — Großbritannien</option>
                </select>
              </div>
              <div class="col-6 d-flex align-items-end">
                <div class="form-check">
                  <input class="form-check-input" type="checkbox" v-model="editForm.accountEnabled" id="editEnabled" />
                  <label class="form-check-label" for="editEnabled">Konto aktiv</label>
                </div>
              </div>
              <div v-if="usersStore.licenses.length" class="col-12">
                <label class="form-label">Lizenzen (Tenant-SKUs)</label>
                <div class="license-edit-list">
                  <div v-for="sku in usersStore.licenses" :key="sku.skuId" class="form-check mb-1">
                    <input
                      class="form-check-input"
                      type="checkbox"
                      :id="'lic-edit-' + sku.skuId"
                      :checked="isLicenseSelected(sku.skuId)"
                      @change="toggleEditLicense(sku.skuId)"
                    />
                    <label class="form-check-label" :for="'lic-edit-' + sku.skuId" style="font-size:0.85rem;">
                      {{ licenseLabel(sku.skuId) }} — <span style="font-family:monospace;color:#8b949e;">{{ sku.skuPartNumber }}</span>
                      <span v-if="sku.prepaidUnits?.enabled != null" style="color:#484f58;font-size:0.72rem;margin-left:0.35rem;">
                        ({{ licenseFreeTenant(sku) }} frei im Tenant)
                      </span>
                    </label>
                  </div>
                </div>
                <div style="font-size:0.72rem;color:#8b949e;margin-top:0.35rem;">
                  Zum Zuweisen neuer Lizenzen ist ein Nutzungsstandort erforderlich.
                </div>
              </div>
              <div class="col-12">
                <label class="form-label">UPN (nicht änderbar)</label>
                <input :value="editModal.user?.userPrincipalName" type="text" class="form-control" disabled />
              </div>
            </div>
          </div>
          <div class="modal-footer">
            <button type="button" class="btn btn-secondary btn-sm" @click="editModal.show = false">Abbrechen</button>
            <button type="button" class="btn btn-primary btn-sm" @click="saveUser" :disabled="editModal.saving">
              <i class="bi bi-check2 me-1"></i>
              {{ editModal.saving ? 'Speichert...' : 'Speichern' }}
            </button>
          </div>
        </div>
      </div>
    </div>

    <!-- Password Reset Modal -->
    <div v-if="pwModal.show" class="modal d-block" tabindex="-1" style="background:rgba(0,0,0,0.6);">
      <div class="modal-dialog modal-lg pw-modal-dialog">
        <div class="modal-content">
          <div class="modal-header">
            <h5 class="modal-title">
              <i class="bi bi-key me-2" style="color:#d29922;"></i>
              Passwort zurücksetzen
            </h5>
            <button type="button" class="btn-close" @click="pwModal.show = false"></button>
          </div>
          <div class="modal-body pw-modal-body">
            <div class="pw-modal-user-line">
              <span style="color:#8b949e;font-size:0.85rem;">Benutzer</span>
              <span class="pw-modal-upn">{{ pwModal.user?.userPrincipalName }}</span>
            </div>
            <div class="mb-3">
              <label class="form-label">Neues Passwort</label>
              <PasswordInput v-model="pwForm.newPassword" />
            </div>
            <div class="form-check">
              <input class="form-check-input" type="checkbox" v-model="pwForm.forceChange" id="pwForce" />
              <label class="form-check-label" for="pwForce">Bei nächster Anmeldung Passwort ändern</label>
            </div>
            <div v-if="pwModal.error" class="mt-3" style="color:#f85149;font-size:0.83rem;">
              <i class="bi bi-exclamation-triangle me-1"></i>{{ pwModal.error }}
            </div>
          </div>
          <div class="modal-footer">
            <button type="button" class="btn btn-secondary btn-sm" @click="pwModal.show = false">Abbrechen</button>
            <button type="button" class="btn btn-warning btn-sm" @click="doPasswordReset" :disabled="pwModal.saving || !validatePassword(pwForm.newPassword).valid">
              <i class="bi bi-key me-1"></i>
              {{ pwModal.saving ? 'Setzt zurück...' : 'Passwort zurücksetzen' }}
            </button>
          </div>
        </div>
      </div>
    </div>

    <!-- MFA Reset Modal -->
    <div v-if="mfaModal.show" class="modal d-block" tabindex="-1" style="background:rgba(0,0,0,0.6);">
      <div class="modal-dialog mfa-modal-dialog">
        <div class="modal-content">
          <div class="modal-header">
            <h5 class="modal-title">
              <i class="bi bi-shield-exclamation me-2" style="color:#f85149;"></i>
              MFA / 2FA zurücksetzen
            </h5>
            <button type="button" class="btn-close" @click="mfaModal.show = false"></button>
          </div>
          <div class="modal-body">
            <div class="alert" style="background:rgba(248,81,73,0.1);border:1px solid rgba(248,81,73,0.25);color:#f85149;border-radius:6px;font-size:0.85rem;">
              <i class="bi bi-exclamation-triangle-fill me-2"></i>
              <strong>Achtung:</strong> Alle MFA-Authentifizierungsmethoden (Authenticator App, TOTP, etc.) werden entfernt.
              Der Benutzer muss MFA beim nächsten Login neu einrichten.
            </div>
            <p style="font-size:0.875rem;color:#8b949e;">
              Benutzer: <strong style="color:#e6edf3;">{{ mfaModal.user?.displayName }}</strong><br>
              UPN: <span style="font-family:monospace;font-size:0.82rem;">{{ mfaModal.user?.userPrincipalName }}</span>
            </p>
          </div>
          <div class="modal-footer">
            <button type="button" class="btn btn-secondary btn-sm" @click="mfaModal.show = false">Abbrechen</button>
            <button type="button" class="btn btn-danger btn-sm" @click="doMfaReset" :disabled="mfaModal.saving">
              <i class="bi bi-shield-x me-1"></i>
              {{ mfaModal.saving ? 'Wird zurückgesetzt...' : 'MFA zurücksetzen' }}
            </button>
          </div>
        </div>
      </div>
    </div>

    <!-- Confirm Toggle Modal -->
    <div v-if="toggleModal.show" class="modal d-block" tabindex="-1" style="background:rgba(0,0,0,0.6);">
      <div class="modal-dialog">
        <div class="modal-content">
          <div class="modal-header">
            <h5 class="modal-title">
              <i class="bi me-2" :class="toggleModal.user?.accountEnabled ? 'bi-person-slash text-danger' : 'bi-person-check text-success'"></i>
              Konto {{ toggleModal.user?.accountEnabled ? 'deaktivieren' : 'aktivieren' }}
            </h5>
            <button type="button" class="btn-close" @click="toggleModal.show = false"></button>
          </div>
          <div class="modal-body" style="font-size:0.875rem;">
            Konto von <strong>{{ toggleModal.user?.displayName }}</strong> wirklich
            {{ toggleModal.user?.accountEnabled ? 'deaktivieren' : 'aktivieren' }}?
          </div>
          <div class="modal-footer">
            <button type="button" class="btn btn-secondary btn-sm" @click="toggleModal.show = false">Abbrechen</button>
            <button type="button"
              class="btn btn-sm"
              :class="toggleModal.user?.accountEnabled ? 'btn-danger' : 'btn-success'"
              @click="doToggleUser"
              :disabled="toggleModal.saving"
            >
              {{ toggleModal.saving ? 'Wird gespeichert...' : (toggleModal.user?.accountEnabled ? 'Deaktivieren' : 'Aktivieren') }}
            </button>
          </div>
        </div>
      </div>
    </div>

    <!-- Delete User Modal -->
    <div v-if="deleteModal.show" class="modal d-block" tabindex="-1" style="background:rgba(0,0,0,0.6);">
      <div class="modal-dialog modal-lg delete-modal-dialog">
        <div class="modal-content">
          <div class="modal-header">
            <h5 class="modal-title">
              <i class="bi bi-trash me-2" style="color:#f85149;"></i>
              Benutzer löschen
            </h5>
            <button type="button" class="btn-close" @click="closeDelete"></button>
          </div>
          <div class="modal-body delete-modal-body" style="font-size:0.9rem;">
            <div class="alert" style="background:rgba(248,81,73,0.1);border:1px solid rgba(248,81,73,0.25);color:#f85149;border-radius:6px;">
              <i class="bi bi-exclamation-triangle-fill me-2"></i>
              <strong>Achtung:</strong> Dieser Benutzer wird endgültig gelöscht.
            </div>
            <div class="delete-modal-user-info">
              Benutzer: <strong class="delete-modal-display-name">{{ deleteModal.user?.displayName }}</strong>
              <div class="delete-modal-upn-row">
                <span class="delete-modal-label">UPN:</span>
                <span class="delete-modal-upn">{{ deleteModal.user?.userPrincipalName }}</span>
              </div>
            </div>
            <label class="form-label">UPN zur Bestätigung eintippen</label>
            <input v-model="deleteModal.confirmUpn" type="text" class="form-control" style="font-family:monospace;" />
            <div v-if="deleteModal.error" class="mt-2" style="color:#f85149;font-size:0.83rem;">
              <i class="bi bi-exclamation-triangle me-1"></i>{{ deleteModal.error }}
            </div>
          </div>
          <div class="modal-footer">
            <button type="button" class="btn btn-secondary btn-sm" @click="deleteModal.saving ? cancelRunningPs() : closeDelete()">{{ deleteModal.saving ? 'Stoppen' : 'Abbrechen' }}</button>
            <button
              type="button"
              class="btn btn-danger btn-sm"
              @click="doDeleteUser"
              :disabled="deleteModal.saving || deleteModal.confirmUpn !== deleteModal.user?.userPrincipalName"
            >
              <i class="bi bi-trash me-1"></i>
              {{ deleteModal.saving ? 'Löscht...' : 'Endgültig löschen' }}
            </button>
          </div>
        </div>
      </div>
    </div>

    <!-- Add selected users to directory group -->
    <div v-if="groupPickerModal.show" class="modal d-block" tabindex="-1" style="background:rgba(0,0,0,0.6);">
      <div class="modal-dialog modal-lg">
        <div class="modal-content">
          <div class="modal-header">
            <h5 class="modal-title">
              <i class="bi bi-people me-2" style="color:#58a6ff;"></i>
              Zur Gruppe hinzufügen
            </h5>
            <button type="button" class="btn-close" :disabled="groupPickerModal.running" @click="closeGroupPickerModal"></button>
          </div>
          <div class="modal-body">
            <p class="small mb-2" style="color:#8b949e;">
              <strong style="color:#e6edf3;">{{ groupPickerModal.userCount }}</strong> Benutzer werden der gewählten Gruppe zugeordnet.
              Bereits vorhandene Mitglieder werden übersprungen.
            </p>
            <div class="input-group input-group-sm mb-2">
              <span class="input-group-text"><i class="bi bi-search"></i></span>
              <input
                v-model="groupSearchQuery"
                type="text"
                class="form-control"
                placeholder="Gruppe suchen (Name, E-Mail-Alias)..."
                :disabled="groupsStore.loading || groupPickerModal.running"
              />
            </div>
            <div v-if="groupsStore.loading" class="text-center py-4" style="color:#8b949e;">
              <div class="spinner-border spinner-border-sm me-2" style="color:#58a6ff;"></div>
              Gruppen werden geladen...
            </div>
            <div v-else-if="!filteredDirectoryGroups.length" class="py-3 text-center small" style="color:#8b949e;">
              Keine Gruppen passend zum Filter.
            </div>
            <div v-else class="group-picker-list">
              <label
                v-for="g in filteredDirectoryGroups"
                :key="g.id"
                class="d-flex align-items-start gap-2 py-2 px-2 group-picker-row"
                :class="{ 'group-picker-row-active': groupPickerModal.selectedGroupId === g.id }"
              >
                <input
                  v-model="groupPickerModal.selectedGroupId"
                  type="radio"
                  class="form-check-input mt-1"
                  :value="g.id"
                  :disabled="groupPickerModal.running"
                />
                <span class="flex-grow-1" style="min-width:0;">
                  <span class="d-block fw-medium" style="color:#e6edf3;">{{ g.displayName || g.id }}</span>
                  <span v-if="g.mailNickname" class="d-block font-monospace small" style="color:#8b949e;">{{ g.mailNickname }}</span>
                  <span class="badge rounded-pill me-1 mt-1" style="font-size:0.65rem;background:#30363d;color:#8b949e;">{{ groupKindLabel(g) }}</span>
                </span>
              </label>
            </div>
          </div>
          <div class="modal-footer flex-wrap gap-2">
            <span v-if="groupPickerModal.selectedGroupId" class="me-auto small" style="color:#8b949e;">
              Gewählt: <strong style="color:#e6edf3;">{{ selectedGroupDisplayName }}</strong>
            </span>
            <button type="button" class="btn btn-secondary btn-sm" @click="groupPickerModal.running ? cancelRunningPs() : closeGroupPickerModal()">{{ groupPickerModal.running ? 'Stoppen' : 'Abbrechen' }}</button>
            <button
              type="button"
              class="btn btn-primary btn-sm"
              :disabled="groupPickerModal.running || !groupPickerModal.selectedGroupId || groupsStore.loading"
              @click="runAddUsersToGroup"
            >
              {{ groupPickerModal.running ? 'Wird ausgeführt...' : 'Hinzufügen' }}
            </button>
          </div>
        </div>
      </div>
    </div>

    <!-- Batch MFA reset -->
    <div v-if="batchMfaModal.show" class="modal d-block" tabindex="-1" style="background:rgba(0,0,0,0.6);">
      <div class="modal-dialog modal-lg">
        <div class="modal-content">
          <div class="modal-header">
            <h5 class="modal-title">
              <i class="bi bi-shield-exclamation me-2" style="color:#f85149;"></i>
              MFA / 2FA zurücksetzen (Batch)
            </h5>
            <button type="button" class="btn-close" :disabled="batchMfaModal.running" @click="batchMfaModal.show = false"></button>
          </div>
          <div class="modal-body">
            <div class="alert" style="background:rgba(248,81,73,0.1);border:1px solid rgba(248,81,73,0.25);color:#f85149;border-radius:6px;font-size:0.85rem;">
              <i class="bi bi-exclamation-triangle-fill me-2"></i>
              MFA-Methoden werden für alle ausgewählten Benutzer entfernt (nacheinander ausgeführt).
            </div>
            <ul class="batch-user-list list-unstyled mb-0 small" style="color:#8b949e;">
              <li v-for="t in batchMfaModal.targets" :key="t.userPrincipalName" class="py-1 border-bottom border-secondary border-opacity-25">
                <strong style="color:#e6edf3;">{{ t.displayName }}</strong>
                <span class="d-block font-monospace" style="font-size:0.78rem;">{{ t.userPrincipalName }}</span>
              </li>
            </ul>
          </div>
          <div class="modal-footer">
            <button type="button" class="btn btn-secondary btn-sm" @click="batchMfaModal.running ? cancelRunningPs() : (batchMfaModal.show = false)">{{ batchMfaModal.running ? 'Stoppen' : 'Abbrechen' }}</button>
            <button type="button" class="btn btn-danger btn-sm" :disabled="batchMfaModal.running" @click="runBatchMfa">
              <i class="bi bi-shield-x me-1"></i>
              {{ batchMfaModal.running ? 'Wird ausgeführt...' : 'Für alle zurücksetzen' }}
            </button>
          </div>
        </div>
      </div>
    </div>

    <!-- Batch deactivate -->
    <div v-if="batchDeactivateModal.show" class="modal d-block" tabindex="-1" style="background:rgba(0,0,0,0.6);">
      <div class="modal-dialog modal-lg">
        <div class="modal-content">
          <div class="modal-header">
            <h5 class="modal-title">
              <i class="bi bi-person-slash me-2 text-danger"></i>
              Konten deaktivieren (Batch)
            </h5>
            <button type="button" class="btn-close" :disabled="batchDeactivateModal.running" @click="batchDeactivateModal.show = false"></button>
          </div>
          <div class="modal-body">
            <p class="small" style="color:#8b949e;">
              Es werden <strong style="color:#e6edf3;">{{ batchDeactivateModal.targets.length }}</strong> aktive Konten deaktiviert.
            </p>
            <ul class="batch-user-list list-unstyled mb-0 small" style="color:#8b949e;">
              <li v-for="t in batchDeactivateModal.targets" :key="t.userPrincipalName" class="py-1 border-bottom border-secondary border-opacity-25">
                <strong style="color:#e6edf3;">{{ t.displayName }}</strong>
                <span class="d-block font-monospace" style="font-size:0.78rem;">{{ t.userPrincipalName }}</span>
              </li>
            </ul>
          </div>
          <div class="modal-footer">
            <button type="button" class="btn btn-secondary btn-sm" @click="batchDeactivateModal.running ? cancelRunningPs() : (batchDeactivateModal.show = false)">{{ batchDeactivateModal.running ? 'Stoppen' : 'Abbrechen' }}</button>
            <button type="button" class="btn btn-danger btn-sm" :disabled="batchDeactivateModal.running" @click="runBatchDeactivate">
              {{ batchDeactivateModal.running ? 'Wird ausgeführt...' : 'Alle deaktivieren' }}
            </button>
          </div>
        </div>
      </div>
    </div>

    <!-- Batch activate -->
    <div v-if="batchActivateModal.show" class="modal d-block" tabindex="-1" style="background:rgba(0,0,0,0.6);">
      <div class="modal-dialog modal-lg">
        <div class="modal-content">
          <div class="modal-header">
            <h5 class="modal-title">
              <i class="bi bi-person-check me-2 text-success"></i>
              Konten aktivieren (Batch)
            </h5>
            <button type="button" class="btn-close" :disabled="batchActivateModal.running" @click="batchActivateModal.show = false"></button>
          </div>
          <div class="modal-body">
            <p class="small" style="color:#8b949e;">
              Es werden <strong style="color:#e6edf3;">{{ batchActivateModal.targets.length }}</strong> deaktivierte Konten aktiviert.
            </p>
            <ul class="batch-user-list list-unstyled mb-0 small" style="color:#8b949e;">
              <li v-for="t in batchActivateModal.targets" :key="t.userPrincipalName" class="py-1 border-bottom border-secondary border-opacity-25">
                <strong style="color:#e6edf3;">{{ t.displayName }}</strong>
                <span class="d-block font-monospace" style="font-size:0.78rem;">{{ t.userPrincipalName }}</span>
              </li>
            </ul>
          </div>
          <div class="modal-footer">
            <button type="button" class="btn btn-secondary btn-sm" @click="batchActivateModal.running ? cancelRunningPs() : (batchActivateModal.show = false)">{{ batchActivateModal.running ? 'Stoppen' : 'Abbrechen' }}</button>
            <button type="button" class="btn btn-success btn-sm" :disabled="batchActivateModal.running" @click="runBatchActivate">
              {{ batchActivateModal.running ? 'Wird ausgeführt...' : 'Alle aktivieren' }}
            </button>
          </div>
        </div>
      </div>
    </div>

    <!-- Batch set department -->
    <div v-if="batchDeptModal.show" class="modal d-block" tabindex="-1" style="background:rgba(0,0,0,0.6);">
      <div class="modal-dialog modal-lg">
        <div class="modal-content">
          <div class="modal-header">
            <h5 class="modal-title">
              <i class="bi bi-building me-2 text-primary"></i>
              Abteilung setzen (Batch)
            </h5>
            <button type="button" class="btn-close" :disabled="batchDeptModal.running" @click="batchDeptModal.show = false"></button>
          </div>
          <div class="modal-body">
            <label class="form-label">Abteilung für <strong style="color:#e6edf3;">{{ batchDeptModal.targets.length }}</strong> Benutzer</label>
            <input v-model="batchDeptModal.value" type="text" class="form-control mb-3" placeholder="z. B. 2025" :disabled="batchDeptModal.running" @keyup.enter="runBatchSetDept" />
            <ul class="batch-user-list list-unstyled mb-0 small" style="color:#8b949e;">
              <li v-for="t in batchDeptModal.targets" :key="t.userPrincipalName" class="py-1 border-bottom border-secondary border-opacity-25">
                <strong style="color:#e6edf3;">{{ t.displayName }}</strong>
                <span class="d-block font-monospace" style="font-size:0.78rem;">{{ t.userPrincipalName }}<span v-if="t.department" class="text-secondary"> — derzeit: {{ t.department }}</span></span>
              </li>
            </ul>
          </div>
          <div class="modal-footer">
            <button type="button" class="btn btn-secondary btn-sm" @click="batchDeptModal.running ? cancelRunningPs() : (batchDeptModal.show = false)">{{ batchDeptModal.running ? 'Stoppen' : 'Abbrechen' }}</button>
            <button type="button" class="btn btn-primary btn-sm" :disabled="batchDeptModal.running || !batchDeptModal.value.trim()" @click="runBatchSetDept">
              {{ batchDeptModal.running ? 'Wird ausgeführt...' : 'Abteilung setzen' }}
            </button>
          </div>
        </div>
      </div>
    </div>

    <!-- Batch assign license -->
    <div v-if="batchLicenseModal.show" class="modal d-block" tabindex="-1" style="background:rgba(0,0,0,0.6);">
      <div class="modal-dialog modal-lg">
        <div class="modal-content">
          <div class="modal-header">
            <h5 class="modal-title">
              <i class="bi bi-key me-2 text-primary"></i>
              Lizenz zuweisen (Batch)
            </h5>
            <button type="button" class="btn-close" :disabled="batchLicenseModal.running" @click="batchLicenseModal.show = false"></button>
          </div>
          <div class="modal-body">
            <label class="form-label">Lizenz für <strong style="color:#e6edf3;">{{ batchLicenseModal.targets.length }}</strong> Benutzer</label>
            <select v-model="batchLicenseModal.skuId" class="form-select mb-2" :disabled="batchLicenseModal.running || !usersStore.licenses.length">
              <option value="">— Lizenz wählen —</option>
              <option v-for="sku in usersStore.licenses" :key="sku.skuId" :value="sku.skuId">
                {{ licenseLabel(sku.skuId) }} — {{ licenseFreeTenant(sku) }} frei im Tenant
              </option>
            </select>
            <div class="alert py-2 px-3 mb-2" style="background:rgba(88,166,255,0.08);border:1px solid rgba(88,166,255,0.2);color:#8b949e;font-size:0.83rem;">
              Alle anderen Lizenzen der ausgewählten Benutzer werden entfernt — am Ende nur die gewählte SKU.
            </div>
            <div v-if="batchLicenseModal.noUsageCount" class="alert py-2 px-3 mb-2" style="background:rgba(210,153,34,0.1);border:1px solid rgba(210,153,34,0.25);color:#d29922;font-size:0.83rem;">
              <i class="bi bi-exclamation-triangle me-1"></i>
              {{ batchLicenseModal.noUsageCount }} ohne Nutzungsstandort — werden übersprungen.
            </div>
            <ul class="batch-user-list list-unstyled mb-0 small" style="color:#8b949e;max-height:240px;overflow-y:auto;">
              <li v-for="t in batchLicenseModal.targets" :key="t.userPrincipalName" class="py-1 border-bottom border-secondary border-opacity-25">
                <strong style="color:#e6edf3;">{{ t.displayName }}</strong>
                <span class="d-block font-monospace" style="font-size:0.78rem;">
                  {{ t.userPrincipalName }}
                  <span v-if="!t.usageLocation" class="text-warning"> — kein Nutzungsstandort</span>
                  <span v-else-if="t.onlyTargetSku" class="text-secondary"> — hat bereits nur diese Lizenz</span>
                  <span v-else-if="t.otherLicenseCount" class="text-secondary"> — {{ t.otherLicenseCount }} andere Lizenz(en) werden entfernt</span>
                </span>
              </li>
            </ul>
          </div>
          <div class="modal-footer">
            <button type="button" class="btn btn-secondary btn-sm" @click="batchLicenseModal.running ? cancelRunningPs() : (batchLicenseModal.show = false)">{{ batchLicenseModal.running ? 'Stoppen' : 'Abbrechen' }}</button>
            <button type="button" class="btn btn-primary btn-sm" :disabled="batchLicenseModal.running || !batchLicenseModal.skuId" @click="runBatchSetLicense">
              {{ batchLicenseModal.running ? 'Wird ausgeführt...' : 'Lizenz zuweisen' }}
            </button>
          </div>
        </div>
      </div>
    </div>

    <!-- Batch set office -->
    <div v-if="batchOfficeModal.show" class="modal d-block" tabindex="-1" style="background:rgba(0,0,0,0.6);">
      <div class="modal-dialog modal-lg">
        <div class="modal-content">
          <div class="modal-header">
            <h5 class="modal-title">
              <i class="bi bi-door-open me-2 text-primary"></i>
              Büro setzen (Batch)
            </h5>
            <button type="button" class="btn-close" :disabled="batchOfficeModal.running" @click="batchOfficeModal.show = false"></button>
          </div>
          <div class="modal-body">
            <label class="form-label">Büro für <strong style="color:#e6edf3;">{{ batchOfficeModal.targets.length }}</strong> Benutzer</label>
            <input v-model="batchOfficeModal.value" type="text" class="form-control mb-3" placeholder="z. B. Raum 101" :disabled="batchOfficeModal.running" @keyup.enter="runBatchSetOffice" />
            <ul class="batch-user-list list-unstyled mb-0 small" style="color:#8b949e;">
              <li v-for="t in batchOfficeModal.targets" :key="t.userPrincipalName" class="py-1 border-bottom border-secondary border-opacity-25">
                <strong style="color:#e6edf3;">{{ t.displayName }}</strong>
                <span class="d-block font-monospace" style="font-size:0.78rem;">{{ t.userPrincipalName }}<span v-if="t.officeLocation" class="text-secondary"> — derzeit: {{ t.officeLocation }}</span></span>
              </li>
            </ul>
          </div>
          <div class="modal-footer">
            <button type="button" class="btn btn-secondary btn-sm" @click="batchOfficeModal.running ? cancelRunningPs() : (batchOfficeModal.show = false)">{{ batchOfficeModal.running ? 'Stoppen' : 'Abbrechen' }}</button>
            <button type="button" class="btn btn-primary btn-sm" :disabled="batchOfficeModal.running || !batchOfficeModal.value.trim()" @click="runBatchSetOffice">
              {{ batchOfficeModal.running ? 'Wird ausgeführt...' : 'Büro setzen' }}
            </button>
          </div>
        </div>
      </div>
    </div>

    <!-- Batch delete -->
    <div v-if="batchDeleteModal.show" class="modal d-block" tabindex="-1" style="background:rgba(0,0,0,0.6);">
      <div class="modal-dialog modal-lg delete-modal-dialog">
        <div class="modal-content">
          <div class="modal-header">
            <h5 class="modal-title">
              <i class="bi bi-trash me-2" style="color:#f85149;"></i>
              Benutzer löschen (Batch)
            </h5>
            <button type="button" class="btn-close" :disabled="batchDeleteModal.running" @click="closeBatchDelete"></button>
          </div>
          <div class="modal-body delete-modal-body">
            <div class="alert" style="background:rgba(248,81,73,0.1);border:1px solid rgba(248,81,73,0.25);color:#f85149;border-radius:6px;">
              <i class="bi bi-exclamation-triangle-fill me-2"></i>
              <strong>Achtung:</strong> {{ batchDeleteModal.targets.length }} Benutzer werden endgültig gelöscht (Graph Batch).
            </div>
            <ul class="batch-user-list list-unstyled mb-3 small" style="color:#8b949e;">
              <li v-for="t in batchDeleteModal.targets" :key="t.userPrincipalName" class="py-1 border-bottom border-secondary border-opacity-25">
                <strong style="color:#e6edf3;">{{ t.displayName }}</strong>
                <span class="d-block font-monospace" style="font-size:0.78rem;">{{ t.userPrincipalName }}</span>
              </li>
            </ul>
            <label class="form-label">Zur Bestätigung <strong>{{ batchDeleteConfirmWord }}</strong> eintippen</label>
            <input v-model="batchDeleteModal.confirmText" type="text" class="form-control" style="font-family:monospace;" :disabled="batchDeleteModal.running" />
            <div v-if="batchDeleteModal.error" class="mt-2" style="color:#f85149;font-size:0.83rem;">
              <i class="bi bi-exclamation-triangle me-1"></i>{{ batchDeleteModal.error }}
            </div>
          </div>
          <div class="modal-footer">
            <button type="button" class="btn btn-secondary btn-sm" @click="batchDeleteModal.running ? cancelRunningPs() : closeBatchDelete()">{{ batchDeleteModal.running ? 'Stoppen' : 'Abbrechen' }}</button>
            <button
              type="button"
              class="btn btn-danger btn-sm"
              :disabled="batchDeleteModal.running || batchDeleteModal.confirmText !== batchDeleteConfirmWord"
              @click="runBatchDelete"
            >
              <i class="bi bi-trash me-1"></i>
              {{ batchDeleteModal.running ? 'Löscht...' : 'Alle endgültig löschen' }}
            </button>
          </div>
        </div>
      </div>
    </div>
  </div>
</template>

<script setup>
import { ref, computed, reactive, watch, onMounted } from 'vue'
import { useUsersStore } from '../stores/usersStore'
import { useAuthStore } from '../stores/authStore'
import { useGroupsStore } from '../stores/groupsStore'
import PasswordInput from '../components/PasswordInput.vue'
import MultiSelectFilter, { MSF_NONE } from '../components/MultiSelectFilter.vue'
import { validatePassword } from '../utils/passwordValidator.js'
import { humanLicenseLabel } from '../utils/licenseLabel.js'
import { cancelRunningPs, resetPsCancel, psCancelRequested } from '../utils/cancelPs'
import { copyUpnsToClipboard } from '../utils/copyUpns.js'
import { isOnPremMasteredUser, onPremSyncEditHint } from '../utils/userSync.js'
import { toCsv, csvBlob } from '../utils/csvExport.js'
import { downloadBlob } from '../utils/downloadFile.js'

const usersStore = useUsersStore()
const authStore = useAuthStore()
const groupsStore = useGroupsStore()

// Statische (nicht-dynamische) Gruppen aus dem geteilten groupsStore — dynamische erlauben kein manuelles Hinzufügen
const assignableGroups = computed(() => groupsStore.groups.filter((g) => !g.isDynamic))

// ---- Filters & Sorting ----
const searchQuery = ref('')
const filterStatus = ref('all')
const filterDepts = ref([])
const filterDeptsInvert = ref(false)
const filterLicenseSkus = ref([])
const filterLicenseInvert = ref(false)
const filterOffices = ref([])
const filterOfficesInvert = ref(false)
const sortKey = ref('displayName')
const sortDir = ref(1) // 1 = asc, -1 = desc
const currentPage = ref(1)
const pageSizeOptions = [50, 100, 200, 400, 800]
const pageSize = ref(50)

const departments = computed(() => {
  const depts = new Set(usersStore.users.map(u => u.department).filter(Boolean))
  return [...depts].sort()
})
// Optionen für MultiSelectFilter ({ value, label }); '__none__' = Benutzer ohne Abteilung.
const deptOptions = computed(() => {
  const opts = departments.value.map((d) => ({ value: d, label: d }))
  if (usersStore.users.some((u) => !u.department)) opts.push({ value: '__none__', label: '(ohne Abteilung)' })
  return opts
})
// Büro-Optionen (z.B. Schuljahr-Stempel "SJ 2026/27"); '__none__' = Benutzer ohne Büro.
const officeOptions = computed(() => {
  const opts = [...new Set(usersStore.users.map((u) => u.officeLocation).filter(Boolean))].sort().map((o) => ({ value: o, label: o }))
  if (usersStore.users.some((u) => !u.officeLocation)) opts.push({ value: '__none__', label: '(ohne Büro)' })
  return opts
})
// '__none__' = Benutzer ohne zugewiesene Lizenz.
const licenseOptions = computed(() => {
  const opts = usersStore.licenses.map((sku) => ({ value: String(sku.skuId), label: licenseLabel(sku.skuId) }))
  if (usersStore.users.some((u) => !(u.assignedLicenses || []).length)) opts.push({ value: '__none__', label: '(ohne Lizenz)' })
  return opts
})

const filteredUsers = computed(() => {
  let list = usersStore.users
  const q = searchQuery.value.toLowerCase()
  if (q) {
    list = list.filter(u =>
      nameOf(u).toLowerCase().includes(q) ||
      u.userPrincipalName?.toLowerCase().includes(q) ||
      u.department?.toLowerCase().includes(q) ||
      u.jobTitle?.toLowerCase().includes(q) ||
      u.officeLocation?.toLowerCase().includes(q)
    )
  }
  if (filterStatus.value === 'active') list = list.filter(u => u.accountEnabled)
  if (filterStatus.value === 'inactive') list = list.filter(u => !u.accountEnabled)
  if (filterDepts.value.includes(MSF_NONE)) { if (!filterDeptsInvert.value) list = [] }
  else if (filterDepts.value.length) {
    const want = new Set(filterDepts.value)
    const wantNone = want.has('__none__')
    list = list.filter((u) => {
      const match = (wantNone && !u.department) || want.has(u.department)
      return filterDeptsInvert.value ? !match : match
    })
  }
  if (filterLicenseSkus.value.includes(MSF_NONE)) { if (!filterLicenseInvert.value) list = [] }
  else if (filterLicenseSkus.value.length) {
    const want = new Set(filterLicenseSkus.value)
    const wantNone = want.has('__none__')
    list = list.filter((u) => {
      const licenses = u.assignedLicenses || []
      const match = (wantNone && !licenses.length) || licenses.some((l) => want.has(String(l.skuId)))
      return filterLicenseInvert.value ? !match : match
    })
  }
  if (filterOffices.value.includes(MSF_NONE)) { if (!filterOfficesInvert.value) list = [] }
  else if (filterOffices.value.length) {
    const want = new Set(filterOffices.value)
    const wantNone = want.has('__none__')
    list = list.filter((u) => {
      const match = (wantNone && !u.officeLocation) || want.has(u.officeLocation)
      return filterOfficesInvert.value ? !match : match
    })
  }

  return [...list].sort((a, b) => {
    const key = sortKey.value
    if (key === 'lastActivityDateTime') {
      const av = dateSortKey(a[key])
      const bv = dateSortKey(b[key])
      return av < bv ? -sortDir.value : av > bv ? sortDir.value : 0
    }
    const av = (key === 'displayName' ? nameOf(a) : (a[key] || '')).toLowerCase()
    const bv = (key === 'displayName' ? nameOf(b) : (b[key] || '')).toLowerCase()
    return av < bv ? -sortDir.value : av > bv ? sortDir.value : 0
  })
})

const totalPages = computed(() => {
  const len = filteredUsers.value.length
  if (!len) return 1
  return Math.ceil(len / pageSize.value)
})
const paginatedUsers = computed(() => {
  const ps = pageSize.value
  const start = (currentPage.value - 1) * ps
  return filteredUsers.value.slice(start, start + ps)
})

watch([filterStatus, filterDepts, filterDeptsInvert, filterLicenseSkus, filterLicenseInvert, filterOffices, filterOfficesInvert], () => {
  currentPage.value = 1
})

watch(pageSize, () => {
  currentPage.value = 1
})

watch([() => filteredUsers.value.length, pageSize], () => {
  const len = filteredUsers.value.length
  if (!len) return
  const tp = Math.ceil(len / pageSize.value)
  if (currentPage.value > tp) currentPage.value = tp
})

const batchDeleteConfirmWord = 'LÖSCHEN'

const selectedUpns = ref([])
const selectedUserObjects = computed(() => {
  const wanted = new Set(selectedUpns.value)
  return usersStore.users.filter((u) => wanted.has(u.userPrincipalName))
})

function isUserSelected(upn) {
  return selectedUpns.value.includes(upn)
}

function toggleUserSelected(upn) {
  if (selectedUpns.value.includes(upn)) {
    selectedUpns.value = selectedUpns.value.filter((x) => x !== upn)
  } else {
    selectedUpns.value = [...selectedUpns.value, upn]
  }
}

const allFilteredSelected = computed(() => {
  const list = filteredUsers.value
  return list.length > 0 && list.every((u) => selectedUpns.value.includes(u.userPrincipalName))
})

const filteredSelectionIndeterminate = computed(() => {
  const list = filteredUsers.value
  if (!list.length) return false
  const n = list.filter((u) => selectedUpns.value.includes(u.userPrincipalName)).length
  return n > 0 && n < list.length
})

function toggleSelectAll() {
  if (allFilteredSelected.value) {
    clearSelection()
  } else {
    selectedUpns.value = filteredUsers.value.map((u) => u.userPrincipalName)
  }
}

function clearSelection() {
  selectedUpns.value = []
}

watch(
  () => usersStore.users.map((u) => u.userPrincipalName).join('\n'),
  () => {
    const valid = new Set(usersStore.users.map((u) => u.userPrincipalName))
    selectedUpns.value = selectedUpns.value.filter((upn) => valid.has(upn))
  }
)

const batchMfaModal = reactive({ show: false, running: false, targets: [] })
const batchDeactivateModal = reactive({ show: false, running: false, targets: [] })
const batchActivateModal = reactive({ show: false, running: false, targets: [] })
const batchDeptModal = reactive({ show: false, running: false, targets: [], value: '' })
const batchOfficeModal = reactive({ show: false, running: false, targets: [], value: '' })
const batchLicenseModal = reactive({ show: false, running: false, targets: [], skuId: '', noUsageCount: 0 })
const batchDeleteModal = reactive({
  show: false,
  running: false,
  targets: [],
  confirmText: '',
  error: ''
})

const groupPickerModal = reactive({
  show: false,
  running: false,
  selectedGroupId: '',
  userCount: 0
})
const groupSearchQuery = ref('')

const filteredDirectoryGroups = computed(() => {
  const q = groupSearchQuery.value.trim().toLowerCase()
  const list = assignableGroups.value
  if (!q) return list
  return list.filter(
    (g) =>
      (g.displayName || '').toLowerCase().includes(q) ||
      (g.mailNickname || '').toLowerCase().includes(q)
  )
})

const selectedGroupDisplayName = computed(() => {
  const id = groupPickerModal.selectedGroupId
  if (!id) return ''
  const g = assignableGroups.value.find((x) => x.id === id)
  return g?.displayName || id
})

function groupKindLabel(g) {
  const types = g.groupTypes || []
  if (types.includes('Unified')) return 'Microsoft 365'
  if (g.securityEnabled === true) return 'Security'
  return 'Gruppe'
}

async function openAddToGroupModal() {
  if (selectedUserObjects.value.length < 2) return
  groupPickerModal.userCount = selectedUserObjects.value.length
  groupPickerModal.selectedGroupId = ''
  groupSearchQuery.value = ''
  groupPickerModal.running = false
  groupPickerModal.show = true
  if (!groupsStore.groups.length && !groupsStore.loading) await groupsStore.fetchGroupsDetail()
}

function closeGroupPickerModal() {
  if (groupPickerModal.running) return
  groupPickerModal.show = false
}

async function runAddUsersToGroup() {
  if (!groupPickerModal.selectedGroupId) return
  const users = selectedUserObjects.value
  const withIds = users.filter((u) => u.id)
  if (withIds.length < users.length) {
    authStore.showToast('Einige Benutzer ohne Objekt-ID — Liste neu laden (Aktualisieren).', 'warning')
  }
  if (!withIds.length) {
    groupPickerModal.running = false
    return
  }
  groupPickerModal.running = true
  const { ok } = await usersStore.addUsersToGroup({
    groupId: groupPickerModal.selectedGroupId,
    userIds: withIds.map((u) => u.id)
  })
  groupPickerModal.running = false
  if (ok) {
    groupPickerModal.show = false
    clearSelection()
  }
}

function openBatchMfa() {
  if (selectedUserObjects.value.length < 2) return
  batchMfaModal.targets = selectedUserObjects.value.map((u) => ({
    displayName: u.displayName || u.userPrincipalName,
    userPrincipalName: u.userPrincipalName
  }))
  batchMfaModal.show = true
}

function openBatchDeactivate() {
  if (selectedUserObjects.value.length < 2) return
  const actives = selectedUserObjects.value.filter((u) => u.accountEnabled)
  if (!actives.length) {
    authStore.showToast('Keine aktiven Konten in der Auswahl.', 'warning')
    return
  }
  batchDeactivateModal.targets = actives.map((u) => ({
    displayName: u.displayName || u.userPrincipalName,
    userPrincipalName: u.userPrincipalName
  }))
  batchDeactivateModal.show = true
}

function openBatchActivate() {
  if (selectedUserObjects.value.length < 2) return
  const inactives = selectedUserObjects.value.filter((u) => !u.accountEnabled)
  if (!inactives.length) {
    authStore.showToast('Keine deaktivierten Konten in der Auswahl.', 'warning')
    return
  }
  batchActivateModal.targets = inactives.map((u) => ({
    displayName: u.displayName || u.userPrincipalName,
    userPrincipalName: u.userPrincipalName
  }))
  batchActivateModal.show = true
}

function openBatchDelete() {
  if (selectedUserObjects.value.length < 2) return
  batchDeleteModal.targets = selectedUserObjects.value.map((u) => ({
    displayName: u.displayName || u.userPrincipalName,
    userPrincipalName: u.userPrincipalName
  }))
  batchDeleteModal.confirmText = ''
  batchDeleteModal.error = ''
  batchDeleteModal.show = true
}

function closeBatchDelete() {
  if (batchDeleteModal.running) return
  batchDeleteModal.show = false
}

async function runBatchMfa() {
  resetPsCancel()
  batchMfaModal.running = true
  let ok = 0
  let fail = 0
  for (const t of batchMfaModal.targets) {
    if (psCancelRequested.value) break
    const r = await usersStore.resetMfa(t.userPrincipalName, { quietToast: true })
    if (r) ok++
    else fail++
  }
  batchMfaModal.running = false
  batchMfaModal.show = false
  clearSelection()
  authStore.showToast(`MFA (Batch): ${ok} OK${fail ? `, ${fail} fehlgeschlagen` : ''}`, fail ? 'warning' : 'success')
}

async function runBatchDeactivate() {
  batchDeactivateModal.running = true
  await usersStore.setUsersEnabledBatch(
    batchDeactivateModal.targets.map((t) => t.userPrincipalName),
    false
  )
  batchDeactivateModal.running = false
  batchDeactivateModal.show = false
  clearSelection()
}

async function runBatchActivate() {
  batchActivateModal.running = true
  await usersStore.setUsersEnabledBatch(
    batchActivateModal.targets.map((t) => t.userPrincipalName),
    true
  )
  batchActivateModal.running = false
  batchActivateModal.show = false
  clearSelection()
}

function openBatchSetDept() {
  if (selectedUserObjects.value.length < 2) return
  batchDeptModal.targets = selectedUserObjects.value.map((u) => ({
    userPrincipalName: u.userPrincipalName,
    displayName: u.displayName,
    department: u.department || ''
  }))
  batchDeptModal.value = ''
  batchDeptModal.show = true
}

async function runBatchSetDept() {
  const dept = batchDeptModal.value.trim()
  if (!dept) return
  batchDeptModal.running = true
  // Skip users that already have the target department.
  const upns = batchDeptModal.targets
    .filter((t) => (t.department || '') !== dept)
    .map((t) => t.userPrincipalName)
  if (!upns.length) {
    authStore.showToast(`Alle bereits in "${dept}"`, 'info')
    batchDeptModal.running = false
    batchDeptModal.show = false
    return
  }
  const { ok, fail } = await usersStore.setDepartmentBatch(upns, dept)
  const skipped = batchDeptModal.targets.length - upns.length
  const msg = `Abteilung gesetzt: ${ok}${skipped ? `, übersprungen: ${skipped}` : ''}${fail ? `, fehlgeschlagen: ${fail}` : ''}`
  if (fail && !ok) authStore.showToast(msg, 'error')
  else if (fail) authStore.showToast(msg, 'warning')
  else authStore.showToast(msg, 'success')
  batchDeptModal.running = false
  batchDeptModal.show = false
  clearSelection()
}

function openBatchSetOffice() {
  if (selectedUserObjects.value.length < 2) return
  batchOfficeModal.targets = selectedUserObjects.value.map((u) => ({
    userPrincipalName: u.userPrincipalName,
    displayName: u.displayName,
    officeLocation: u.officeLocation || ''
  }))
  batchOfficeModal.value = ''
  batchOfficeModal.show = true
}

async function openBatchSetLicense() {
  if (selectedUserObjects.value.length < 2) return
  if (!usersStore.licenses.length && !usersStore.licensesLoading) {
    await usersStore.fetchLicenses({ quietToast: true })
  }
  batchLicenseModal.skuId = ''
  batchLicenseModal.targets = selectedUserObjects.value.map((u) => ({
    userPrincipalName: u.userPrincipalName,
    displayName: u.displayName || u.userPrincipalName,
    usageLocation: u.usageLocation || '',
    onlyTargetSku: false,
    otherLicenseCount: 0
  }))
  batchLicenseModal.noUsageCount = 0
  batchLicenseModal.show = true
}

function refreshBatchLicenseTargets() {
  const skuId = String(batchLicenseModal.skuId || '')
  batchLicenseModal.targets = selectedUserObjects.value.map((u) => {
    const ids = (u.assignedLicenses || []).map((l) => String(l.skuId))
    const onlyTargetSku = skuId && ids.length === 1 && ids[0] === skuId
    const otherLicenseCount = skuId ? ids.filter((id) => id !== skuId).length : 0
    return {
      userPrincipalName: u.userPrincipalName,
      displayName: u.displayName || u.userPrincipalName,
      usageLocation: u.usageLocation || '',
      onlyTargetSku,
      otherLicenseCount
    }
  })
  batchLicenseModal.noUsageCount = batchLicenseModal.targets.filter((t) => !String(t.usageLocation || '').trim()).length
}

watch(() => batchLicenseModal.skuId, () => {
  if (batchLicenseModal.show) refreshBatchLicenseTargets()
})

async function runBatchSetLicense() {
  const skuId = String(batchLicenseModal.skuId || '').trim()
  if (!skuId) return
  refreshBatchLicenseTargets()
  const upns = batchLicenseModal.targets
    .filter((t) => String(t.usageLocation || '').trim())
    .filter((t) => !t.onlyTargetSku)
    .map((t) => t.userPrincipalName)
  const skippedUsage = batchLicenseModal.noUsageCount
  const skippedOk = batchLicenseModal.targets.filter((t) => t.onlyTargetSku && String(t.usageLocation || '').trim()).length
  if (!upns.length) {
    authStore.showToast('Keine Benutzer zum Zuweisen (alle übersprungen).', 'warning')
    return
  }
  batchLicenseModal.running = true
  const { ok, fail } = await usersStore.setUserLicensesBatch(upns, skuId, { quietToast: true })
  if (ok) void usersStore.fetchLicenses({ quietToast: true })
  const msg = `Lizenz: ${ok} ersetzt${skippedOk ? `, ${skippedOk} hatten sie bereits` : ''}${skippedUsage ? `, ${skippedUsage} ohne Nutzungsstandort` : ''}${fail ? `, ${fail} fehlgeschlagen` : ''}`
  if (fail && !ok) authStore.showToast(msg, 'error')
  else if (fail || skippedUsage || skippedOk) authStore.showToast(msg, 'warning')
  else authStore.showToast(msg, 'success')
  batchLicenseModal.running = false
  batchLicenseModal.show = false
  clearSelection()
}

async function copyBatchUpns() {
  if (selectedUserObjects.value.length < 2) return
  const upns = [...new Set(selectedUserObjects.value.map((u) => u.userPrincipalName).filter(Boolean))]
  await copyUpnsToClipboard(upns, authStore.showToast.bind(authStore))
}

async function runBatchSetOffice() {
  const office = batchOfficeModal.value.trim()
  if (!office) return
  batchOfficeModal.running = true
  const upns = batchOfficeModal.targets
    .filter((t) => (t.officeLocation || '') !== office)
    .map((t) => t.userPrincipalName)
  if (!upns.length) {
    authStore.showToast(`Alle bereits in "${office}"`, 'info')
    batchOfficeModal.running = false
    batchOfficeModal.show = false
    return
  }
  const { ok, fail } = await usersStore.setOfficeLocationBatch(upns, office)
  const skipped = batchOfficeModal.targets.length - upns.length
  const msg = `Büro gesetzt: ${ok}${skipped ? `, übersprungen: ${skipped}` : ''}${fail ? `, fehlgeschlagen: ${fail}` : ''}`
  if (fail && !ok) authStore.showToast(msg, 'error')
  else if (fail) authStore.showToast(msg, 'warning')
  else authStore.showToast(msg, 'success')
  batchOfficeModal.running = false
  batchOfficeModal.show = false
  clearSelection()
}

async function runBatchDelete() {
  if (batchDeleteModal.confirmText !== batchDeleteConfirmWord) {
    batchDeleteModal.error = `Bitte "${batchDeleteConfirmWord}" eintippen.`
    return
  }
  batchDeleteModal.running = true
  batchDeleteModal.error = ''
  const upns = batchDeleteModal.targets.map(t => t.userPrincipalName)
  const { ok, fail } = await usersStore.deleteUsersBatch(upns, { quietToast: true })
  batchDeleteModal.running = false
  batchDeleteModal.show = false
  clearSelection()
  authStore.showToast(
    `Löschen (Batch): ${ok} OK${fail ? `, ${fail} fehlgeschlagen` : ''}`,
    fail ? 'warning' : 'success'
  )
}

function setSort(key) {
  if (sortKey.value === key) sortDir.value *= -1
  else { sortKey.value = key; sortDir.value = 1 }
  currentPage.value = 1
}

function sortIcon(key) {
  if (sortKey.value !== key) return 'bi-chevron-expand text-secondary'
  return sortDir.value === 1 ? 'bi-chevron-up' : 'bi-chevron-down'
}

function dateSortKey(iso) {
  if (!iso) return 0
  const t = new Date(iso).getTime()
  return Number.isNaN(t) ? 0 : t
}

function formatUserDateTime(iso) {
  if (!iso) return '—'
  const d = new Date(iso)
  if (Number.isNaN(d.getTime())) return '—'
  return d.toLocaleString('de-DE', { dateStyle: 'short', timeStyle: 'short' })
}

const UPN_DISPLAY_MAX = 40

function formatUpnDisplay(upn) {
  const s = upn || ''
  if (s.length <= UPN_DISPLAY_MAX) return s
  return `${s.slice(0, UPN_DISPLAY_MAX)}...`
}

// Anzeigename = "Nachname Vorname"; Fallback auf hinterlegten displayName
function nameOf(user) {
  const parts = [user?.surname, user?.givenName].filter(Boolean)
  return parts.length ? parts.join(' ') : (user?.displayName || '')
}

function initials(name) {
  if (!name) return '?'
  return name.split(/\s+/).map(p => p[0]).join('').slice(0, 2).toUpperCase()
}

function licenseLabel(skuId) {
  const sku = usersStore.licenseMap[skuId]
  if (!sku) return skuId?.slice(0, 8) || '?'
  return humanLicenseLabel(sku.skuPartNumber)
}

function exportUsersCsv() {
  const header = ['Name', 'UPN', 'Abteilung', 'Status', 'Lizenzen', 'Jobtitel', 'Büro', 'Letzte Aktivität']
  const rows = filteredUsers.value.map((u) => [
    nameOf(u),
    u.userPrincipalName || '',
    u.department || '',
    u.accountEnabled ? 'Aktiv' : 'Deaktiviert',
    (u.assignedLicenses || []).map((lic) => licenseLabel(lic.skuId)).join('; '),
    u.jobTitle || '',
    u.officeLocation || '',
    formatUserDateTime(u.lastActivityDateTime)
  ])
  const blob = csvBlob(toCsv(header, rows))
  const stamp = new Date().toISOString().slice(0, 10)
  downloadBlob(blob, `benutzer-export-${stamp}.csv`)
}

function licenseFreeTenant(sku) {
  const cap = sku?.prepaidUnits?.enabled
  if (cap == null) return '—'
  const free = Math.max(0, cap - (sku.consumedUnits || 0))
  return String(free)
}

// ---- Edit Modal ----
const editModal = reactive({ show: false, user: null, saving: false })
const editForm = reactive({ givenName: '', surname: '', displayName: '', department: '', jobTitle: '', officeLocation: '', accountEnabled: true, usageLocation: '' })
const editInitialLicenseIds = ref([])
const editSelectedLicenseIds = ref([])
const editOnPremMastered = computed(() => isOnPremMasteredUser(editModal.user))

function isLicenseSelected(skuId) {
  const id = String(skuId || '')
  return editSelectedLicenseIds.value.some((x) => String(x) === id)
}

function toggleEditLicense(skuId) {
  const id = String(skuId || '')
  const arr = editSelectedLicenseIds.value
  const i = arr.findIndex((x) => String(x) === id)
  if (i >= 0) arr.splice(i, 1)
  else arr.push(id)
}

function openEdit(user) {
  editModal.user = user
  editForm.givenName = user.givenName || ''
  editForm.surname = user.surname || ''
  editForm.displayName = user.displayName || ''
  editForm.department = user.department || ''
  editForm.jobTitle = user.jobTitle || ''
  editForm.officeLocation = user.officeLocation || ''
  editForm.accountEnabled = user.accountEnabled !== false
  editForm.usageLocation = user.usageLocation || ''
  editInitialLicenseIds.value = (user.assignedLicenses || []).map((l) => String(l.skuId)).filter(Boolean)
  editSelectedLicenseIds.value = [...editInitialLicenseIds.value]
  editModal.show = true
}

async function saveUser() {
  const upn = editModal.user.userPrincipalName
  editModal.saving = true
  const payload = {
    upn,
    department: editForm.department,
    jobTitle: editForm.jobTitle,
    officeLocation: editForm.officeLocation,
    accountEnabled: editForm.accountEnabled,
    usageLocation: editForm.usageLocation
  }
  if (!editOnPremMastered.value) {
    payload.givenName = editForm.givenName
    payload.surname = editForm.surname
    payload.displayName = editForm.displayName
  }
  const ok = await usersStore.updateUser(payload)
  if (!ok) {
    editModal.saving = false
    return
  }
  const idx = usersStore.users.findIndex((u) => u.userPrincipalName === upn)
  if (idx !== -1) {
    if (editOnPremMastered.value) {
      const { givenName, surname, displayName, ...cloudFields } = editForm
      Object.assign(usersStore.users[idx], cloudFields)
    } else {
      Object.assign(usersStore.users[idx], editForm)
    }
  }

  const initial = editInitialLicenseIds.value
  const selected = [...editSelectedLicenseIds.value]
  const add = selected.filter((id) => !initial.some((x) => String(x) === String(id)))
  const remove = initial.filter((id) => !selected.some((x) => String(x) === String(id)))

  if (add.length > 0 || remove.length > 0) {
    const usage = String(usersStore.users[idx]?.usageLocation || editForm.usageLocation || '').trim()
    if (add.length > 0 && !usage) {
      authStore.showToast('Bitte Nutzungsstandort setzen, bevor Lizenzen zugewiesen werden.', 'error')
      editModal.saving = false
      return
    }
    const licOk = await usersStore.updateUserLicenses({ upn, addSkuIds: add, removeSkuIds: remove })
    if (!licOk) {
      editModal.saving = false
      return
    }
  }

  editModal.saving = false
  editModal.show = false
}

// ---- Password Modal ----
const pwModal = reactive({ show: false, user: null, saving: false, error: '' })
const pwForm = reactive({ newPassword: '', forceChange: true })

function openPasswordReset(user) {
  pwModal.user = user
  pwModal.error = ''
  pwModal.saving = false
  pwForm.newPassword = ''
  pwForm.forceChange = true
  pwForm.show = false
  pwModal.show = true
}

async function doPasswordReset() {
  if (!pwForm.newPassword) return
  pwModal.saving = true
  pwModal.error = ''
  const ok = await usersStore.resetPassword(pwModal.user.userPrincipalName, pwForm.newPassword, pwForm.forceChange)
  pwModal.saving = false
  if (ok) pwModal.show = false
  else pwModal.error = 'Passwort konnte nicht zurückgesetzt werden. Prüfe das Ausgabefenster.'
}

// ---- MFA Modal ----
const mfaModal = reactive({ show: false, user: null, saving: false })

function openMfaReset(user) {
  mfaModal.user = user
  mfaModal.saving = false
  mfaModal.show = true
}

async function doMfaReset() {
  mfaModal.saving = true
  const ok = await usersStore.resetMfa(mfaModal.user.userPrincipalName)
  mfaModal.saving = false
  if (ok) mfaModal.show = false
}

// ---- Toggle Enable/Disable ----
const toggleModal = reactive({ show: false, user: null, saving: false })

function toggleUser(user) {
  toggleModal.user = user
  toggleModal.saving = false
  toggleModal.show = true
}

async function doToggleUser() {
  toggleModal.saving = true
  const ok = await usersStore.updateUser({
    upn: toggleModal.user.userPrincipalName,
    accountEnabled: !toggleModal.user.accountEnabled
  })
  if (ok) {
    const idx = usersStore.users.findIndex(u => u.userPrincipalName === toggleModal.user.userPrincipalName)
    if (idx !== -1) usersStore.users[idx].accountEnabled = !toggleModal.user.accountEnabled
    toggleModal.show = false
  }
  toggleModal.saving = false
}

// ---- Delete Modal ----
const deleteModal = reactive({ show: false, user: null, saving: false, confirmUpn: '', error: '' })

function openDelete(user) {
  deleteModal.user = user
  deleteModal.confirmUpn = ''
  deleteModal.error = ''
  deleteModal.saving = false
  deleteModal.show = true
}

function closeDelete() {
  if (deleteModal.saving) return
  deleteModal.show = false
}

async function doDeleteUser() {
  const upn = deleteModal.user?.userPrincipalName
  if (!upn) return
  if (deleteModal.confirmUpn !== upn) {
    deleteModal.error = 'UPN stimmt nicht überein.'
    return
  }
  deleteModal.saving = true
  deleteModal.error = ''
  const ok = await usersStore.deleteUser(upn)
  deleteModal.saving = false
  if (ok) deleteModal.show = false
  else deleteModal.error = 'Benutzer konnte nicht gelöscht werden. Prüfe das Ausgabefenster.'
}

onMounted(() => {
  if (!usersStore.lastFetched) usersStore.fetchUsers()
})
</script>

<style scoped>
.spin { animation: spin 1s linear infinite; }
@keyframes spin { to { transform: rotate(360deg); } }

.delete-modal-dialog { max-width: min(640px, calc(100vw - 2rem)); }
.delete-modal-body { min-width: 0; overflow-wrap: anywhere; }
.delete-modal-user-info { color: #8b949e; margin-bottom: 0.75rem; min-width: 0; }
.delete-modal-display-name { color: #e6edf3; word-break: break-word; overflow-wrap: anywhere; }
.delete-modal-upn-row { margin-top: 0.35rem; min-width: 0; }
.delete-modal-label { color: #8b949e; font-size: 0.85rem; }
.delete-modal-upn {
  display: block;
  margin-top: 0.2rem;
  font-family: monospace;
  font-size: 0.82rem;
  color: #e6edf3;
  word-break: break-all;
  overflow-wrap: anywhere;
  max-width: 100%;
}

.license-edit-list {
  max-height: 220px;
  overflow: auto;
  padding: 0.5rem 0.75rem;
  border: 1px solid #30363d;
  border-radius: 6px;
  background: rgba(0, 0, 0, 0.15);
}

.mfa-modal-dialog { max-width: min(750px, calc(100vw - 2rem)); }
.pw-modal-dialog { max-width: min(640px, calc(100vw - 2rem)); }
.pw-modal-body { min-width: 0; overflow-wrap: anywhere; }
.pw-modal-user-line { margin-bottom: 1rem; min-width: 0; }
.pw-modal-upn {
  display: block;
  margin-top: 0.25rem;
  font-family: monospace;
  font-size: 0.82rem;
  color: #e6edf3;
  word-break: break-all;
  overflow-wrap: anywhere;
  max-width: 100%;
}

.batch-user-list {
  max-height: 220px;
  overflow: auto;
  margin: 0;
  padding: 0;
}

.group-picker-list {
  max-height: 280px;
  overflow: auto;
  border: 1px solid #30363d;
  border-radius: 6px;
  background: rgba(0, 0, 0, 0.12);
}

.group-picker-row {
  cursor: pointer;
  border-bottom: 1px solid rgba(48, 54, 61, 0.55);
  margin: 0;
}

.group-picker-row:hover {
  background: rgba(88, 166, 255, 0.06);
}

.group-picker-row-active {
  background: rgba(88, 166, 255, 0.12);
}
</style>
