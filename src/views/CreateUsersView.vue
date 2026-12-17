<!-- SPDX-License-Identifier: GPL-3.0-or-later -->
<!-- Copyright (C) Mag. Thomas Michael Weissel <valueerror@gmail.com> -->

<template>
  <div>
    <!-- Header -->
    <div class="page-header">
      <h1 class="page-title">Benutzer erstellen / importieren</h1>
      <p class="page-subtitle">Einzelnen Benutzer anlegen oder per CSV-Datei massenimportieren</p>
    </div>

    <!-- Tabs -->
    <ul class="nav nav-tabs mb-0">
      <li class="nav-item">
        <button class="nav-link" :class="{ active: tab === 'single' }" @click="tab = 'single'">
          <i class="bi bi-person-plus me-1"></i> Einzelner Benutzer
        </button>
      </li>
      <li class="nav-item">
        <button class="nav-link" :class="{ active: tab === 'csv' }" @click="tab = 'csv'">
          <i class="bi bi-file-earmark-spreadsheet me-1"></i> CSV Import
          <span v-if="usersStore.csvEntries.length" class="ms-1" style="font-size:0.7rem;background:rgba(88,166,255,0.15);color:#58a6ff;border-radius:10px;padding:0.1rem 0.4rem;">
            {{ usersStore.csvEntries.length }}
          </span>
        </button>
      </li>
    </ul>

    <!-- Single User Tab -->
    <div v-if="tab === 'single'" class="content-card" style="border-top-left-radius:0;">
      <div class="content-card-body">
        <div class="row g-3" style="max-width:700px;">
          <div class="col-6">
            <label class="form-label">Vorname <span style="color:#f85149;">*</span></label>
            <input v-model="singleForm.vorname" type="text" class="form-control" placeholder="Max" />
          </div>
          <div class="col-6">
            <label class="form-label">Nachname <span style="color:#f85149;">*</span></label>
            <input v-model="singleForm.nachname" type="text" class="form-control" placeholder="Mustermann" />
          </div>
          <div class="col-6">
            <label class="form-label">Abteilung</label>
            <input v-model="singleForm.abteilung" type="text" class="form-control" placeholder="z.B. 3AHIT" />
          </div>
          <div class="col-6">
            <label class="form-label">Büro</label>
            <input v-model="singleForm.officeLocation" type="text" class="form-control" placeholder="z.B. Raum 101" />
          </div>
          <div class="col-6">
            <label class="form-label">Lizenz</label>
            <select v-model="singleForm.licenseSkuId" class="form-select">
              <option value="">Keine Lizenz zuweisen</option>
              <option v-for="sku in usersStore.licenses" :key="sku.skuId" :value="sku.skuId">
                {{ licenseOptionLabel(sku) }}
              </option>
            </select>
          </div>
          <div class="col-12">
            <label class="form-label">Passwort <span style="color:#f85149;">*</span></label>
            <PasswordInput v-model="singleForm.newPassword" hints-position="side">
              <template #below>
                <div class="form-check">
                  <input class="form-check-input" type="checkbox" v-model="singleForm.forceChange" id="singleForce" />
                  <label class="form-check-label" for="singleForce">PW bei nächster Anmeldung ändern</label>
                </div>
              </template>
            </PasswordInput>
          </div>
          <div class="col-12 d-flex align-items-center gap-3 flex-wrap">
            <UpnOrderRadios name="upn-order-single" />
            <button
              class="btn btn-success"
              @click="createSingleUser"
              :disabled="usersStore.bulkRunning || !singleForm.vorname || !singleForm.nachname || !pwValid"
              :title="!pwValid && singleForm.newPassword ? 'Passwort erfüllt nicht die Komplexitätsanforderungen' : ''"
            >
              <i class="bi" :class="usersStore.bulkRunning ? 'bi-arrow-repeat spin' : 'bi-person-plus'"></i>
              {{ usersStore.bulkRunning ? 'Erstellt...' : 'Benutzer erstellen' }}
            </button>
          </div>
        </div>

        <div v-if="singlePreview.upn" style="max-width:700px;margin-top:1rem;">
          <div style="background:rgba(88,166,255,0.08);border:1px solid rgba(88,166,255,0.2);border-radius:6px;padding:0.6rem 0.875rem;font-size:0.82rem;">
            <span style="color:#8b949e;">UPN Vorschau: </span>
            <span style="font-family:monospace;color:#58a6ff;">{{ singlePreview.upn }}</span>
            <span style="color:#8b949e;margin-left:0.75rem;">Anzeigename: </span>
            <span style="color:#e6edf3;">{{ singlePreview.displayName }}</span>
          </div>
        </div>
      </div>
    </div>

    <!-- CSV Import Tab -->
    <div v-if="tab === 'csv'" class="content-card" style="border-top-left-radius:0;border-top-right-radius:0;">
      <div class="content-card-body">
        <!-- Import Area -->
        <div class="d-flex align-items-center gap-2 mb-2 flex-wrap">
          <button class="btn btn-primary" @click="importCsv">
            <i class="bi bi-upload me-1"></i> CSV-Datei importieren
          </button>
          <button v-if="usersStore.csvEntries.length" class="btn btn-outline-secondary" @click="usersStore.csvEntries = []">
            <i class="bi bi-x-circle me-1"></i> Liste leeren
          </button>
        </div>
        <!-- Import options: label column + aligned radio columns (grid, see .csv-opts) -->
        <div class="csv-opts mb-4">
          <span class="csv-opts-label">Schema für Abgleich:</span>
          <UpnOrderRadios name="upn-order-csv" />
          <span class="csv-opts-label">Spalte Klasse:</span>
          <div style="line-height:1.2;" role="radiogroup" aria-label="Klasse verwenden als">
            <span style="color:#8b949e;">Feld:</span>
            <label class="d-inline-flex align-items-center gap-1 mb-0" style="cursor:pointer;color:#e6edf3;">
              <input v-model="klasseAs" class="form-check-input mt-0" type="radio" name="klasse-as" value="abteilung" style="width:14px;height:14px;flex:none;" />
              Abteilung
            </label>
            <label class="d-inline-flex align-items-center gap-1 mb-0" style="cursor:pointer;color:#e6edf3;" :style="{ opacity: idAs === 'position' ? 0.4 : 1 }">
              <input v-model="klasseAs" class="form-check-input mt-0" type="radio" name="klasse-as" value="position" style="width:14px;height:14px;flex:none;" :disabled="idAs === 'position'" />
              Position
            </label>
          </div>
          <span class="csv-opts-label">Spalte bPK-BF:</span>
          <div style="line-height:1.2;" role="radiogroup" aria-label="Schülerkennzahl/bPK-BF verwenden als">
            <span style="color:#8b949e;">Feld:</span>
            <label class="d-inline-flex align-items-center gap-1 mb-0" style="cursor:pointer;color:#e6edf3;">
              <input v-model="idAs" class="form-check-input mt-0" type="radio" name="id-as" value="postalCode" style="width:14px;height:14px;flex:none;" />
              Postleitzahl
            </label>
            <label class="d-inline-flex align-items-center gap-1 mb-0" style="cursor:pointer;color:#e6edf3;" :style="{ opacity: klasseAs === 'position' ? 0.4 : 1 }">
              <input v-model="idAs" class="form-check-input mt-0" type="radio" name="id-as" value="position" style="width:14px;height:14px;flex:none;" :disabled="klasseAs === 'position'" />
              Position
            </label>
          </div>
        </div>

        <!-- CSV Format Info -->
        <div v-if="!usersStore.csvEntries.length" class="mb-4">
          <div style="background:rgba(88,166,255,0.06);border:1px solid rgba(88,166,255,0.15);border-radius:6px;padding:1rem;">
            <div style="font-size:0.85rem;font-weight:600;margin-bottom:0.5rem;">
              <i class="bi bi-info-circle me-1" style="color:#58a6ff;"></i> Erwartetes CSV-Format
            </div>
            <pre style="font-family:monospace;font-size:0.78rem;color:#8b949e;margin:0;white-space:pre-wrap;">Vorname;Nachname;Geburtsdatum;Klasse
Max;Mustermann;01.02.2010;3AHIT
Anna;Schmidt;15.09.2009;4BHIT</pre>
            <div style="font-size:0.78rem;color:#8b949e;margin-top:0.75rem;line-height:1.6;">
              <div style="color:#c9d1d9;font-weight:600;">Spalten → Microsoft-Feld</div>
              <ul style="margin:0.15rem 0 0.5rem;padding-left:1.1rem;">
                <li><strong>Vorname</strong>, <strong>Nachname</strong> → Name + UPN (Pflicht)</li>
                <li><strong>Geburtsdatum</strong> → Passwort = <span style="font-family:monospace;">Präfix.Geburtsdatum</span> (Präfix beim Erstellen)</li>
                <li>
                  <strong>Klasse</strong> (oder Abteilung) → <em>Abteilung</em> (department) <em>oder</em> <em>Position</em> (jobTitle)
                  <div style="font-size:0.72rem;">Ziel oben bei „Spalte Klasse“ wählen.</div>
                </li>
                <li>
                  <strong>Schülerkennzahl</strong>, <strong>BPKBF</strong>, <strong>bPK:BF</strong> oder <strong>ID</strong> → <em>Postleitzahl</em> (postalCode) <em>oder</em> <em>Position</em> (jobTitle)
                </li>
              </ul>
              <div style="color:#c9d1d9;font-weight:600;">Hinweise</div>
              <ul style="margin:0.15rem 0 0;padding-left:1.1rem;">
                <li>Trennzeichen: Semikolon oder Komma</li>
                <li>
                  Encoding: in Excel <strong>„CSV UTF-8“</strong> speichern
                  <div style="font-size:0.72rem;">Normales „CSV“ (Windows-1252) kennt kein Č/Ć — diese Zeichen gehen beim Speichern verloren.</div>
                </li>
                <li>Groß-/Kleinschreibung der Spaltennamen egal</li>
                <li>UPN-Schema oben wählen (gilt für Abgleich + Erstellen)</li>
                <li>
                  Beim Erstellen wählbar:
                  <div style="font-size:0.72rem;">
                    Lizenz · Gruppen · Passwort-Präfix · Passwortwechsel bei Anmeldung · Schülerkennzahl/bPK-BF setzen (ja/nein)<br />
                    Bestehende Benutzer nur aktualisieren: Abteilung/Position und/oder Anzeigename (optional fehlende anlegen)
                  </div>
                </li>
              </ul>
            </div>
            <a href="#" @click.prevent="downloadSampleCsv(sampleCsvUrl, 'user-list.csv')" style="display:inline-block;font-size:0.78rem;margin-top:0.5rem;color:#58a6ff;">
              <i class="bi bi-download me-1"></i> Beispiel-CSV herunterladen
            </a>
          </div>
        </div>

        <!-- CSV Preview Table -->
        <div v-if="usersStore.csvEntries.length">
          <div class="d-flex align-items-center justify-content-between mb-2 flex-wrap gap-2">
            <span style="font-size:0.875rem;font-weight:600;">
              {{ usersStore.csvEntries.length }} Einträge bereit
              <template v-if="usersStore.users.length">
                <span class="ms-2" style="color:#3fb950;">{{ matchCounts.new }} neu</span>
                <span class="ms-2" style="color:#8b949e;">{{ matchCounts.exists }} vorhanden</span>
                <span class="ms-2" style="color:#d29922;">{{ matchCounts.unclear }} unklar</span>
              </template>
              <span v-else class="ms-2" style="font-weight:400;color:#8b949e;">
                {{ usersStore.loading ? 'Benutzerliste wird geladen…' : 'Benutzerliste nicht geladen – kein Abgleich' }}
              </span>
            </span>
            <div class="d-flex align-items-center gap-3 flex-wrap">
              <button v-if="usersStore.bulkRunning" class="btn btn-outline-danger" @click="cancelRunningPs">
                <i class="bi bi-stop-fill"></i> Stoppen
              </button>
              <button class="btn btn-success" @click="openBulkConfirm" :disabled="usersStore.bulkRunning">
                <i class="bi" :class="usersStore.bulkRunning ? 'bi-arrow-repeat spin' : 'bi-play-fill'"></i>
                {{ usersStore.bulkRunning ? 'Läuft...' : 'Benutzer erstellen / aktualisieren' }}
              </button>
            </div>
          </div>

          <div class="table-ms365-hscroll table-ms365-hscroll--y">
            <table class="table table-ms365 csv-preview-table">
              <thead>
                <tr>
                  <th style="width:28px;"></th>
                  <th>#</th>
                  <th>Vorname</th>
                  <th>Nachname</th>
                  <th>{{ klasseLabel }}</th>
                  <th v-if="csvHasId">{{ idLabel }}</th>
                  <th>Geburtsdatum</th>
                  <th>UPN Vorschau</th>
                  <th>Status</th>
                  <th></th>
                </tr>
              </thead>
              <tbody>
                <tr v-for="(entry, i) in usersStore.csvEntries" :key="i" :class="{ 'row-has-error': entryError(entry) }">
                  <td class="text-center">
                    <i
                      v-if="entryError(entry)"
                      class="bi bi-exclamation-triangle-fill"
                      style="color:#f85149;"
                      :title="entryError(entry)"
                    ></i>
                  </td>
                  <td style="color:#8b949e;">{{ i + 1 }}</td>
                  <td><input v-model="entry.vorname" type="text" class="form-control form-control-sm" /></td>
                  <td><input v-model="entry.nachname" type="text" class="form-control form-control-sm" /></td>
                  <td><input v-model="entry.abteilung" type="text" class="form-control form-control-sm" /></td>
                  <td v-if="csvHasId"><input v-model="entry.id" type="text" class="form-control form-control-sm" /></td>
                  <td><input v-model="entry.geburtsdatum" type="text" class="form-control form-control-sm" /></td>
                  <td style="font-family:monospace;font-size:0.72rem;color:#8b949e;">{{ entryLocalPart(entry) }}</td>
                  <td style="font-size:0.8rem;white-space:nowrap;">
                    <span v-if="entryMatches[i]?.status === 'new'" style="color:#3fb950;"><i class="bi bi-plus-circle me-1"></i>neu</span>
                    <span v-else-if="entryMatches[i]?.status === 'exists'" style="color:#8b949e;" :title="entryMatches[i].user.displayName">
                      <i class="bi bi-check-circle me-1"></i>vorhanden
                    </span>
                    <span
                      v-else-if="entryMatches[i]?.status === 'unclear'"
                      style="color:#d29922;"
                      :title="'Ähnlicher Benutzer: ' + entryMatches[i].user.displayName + ' (' + entryMatches[i].user.userPrincipalName + ') – würde neu angelegt'"
                    >
                      <i class="bi bi-question-circle me-1"></i>unklar
                    </span>
                  </td>
                  <td>
                    <button class="btn-action danger" @click="usersStore.csvEntries.splice(i, 1)">
                      <i class="bi bi-trash"></i>
                    </button>
                  </td>
                </tr>
              </tbody>
            </table>
          </div>

          <!-- Add Row -->
          <button class="btn btn-outline-secondary btn-sm mt-2" @click="addEmptyRow">
            <i class="bi bi-plus me-1"></i> Zeile hinzufügen
          </button>
        </div>

        <!-- Failed Users -->
        <div v-if="usersStore.failedUsers.length" class="mt-3">
          <div style="background:rgba(248,81,73,0.1);border:1px solid rgba(248,81,73,0.25);border-radius:6px;padding:0.75rem;">
            <div style="font-size:0.875rem;font-weight:600;color:#f85149;margin-bottom:0.5rem;">
              <i class="bi bi-exclamation-triangle me-1"></i> Fehlgeschlagene Benutzer ({{ usersStore.failedUsers.length }})
            </div>
            <div v-for="u in usersStore.failedUsers" :key="u" style="font-family:monospace;font-size:0.8rem;color:#f85149;">{{ u }}</div>
          </div>
        </div>
      </div>
    </div>

    <!-- Bulk create confirm -->
    <div v-if="bulkConfirm.show" class="modal d-block" tabindex="-1" style="background:rgba(0,0,0,0.6);">
      <div class="modal-dialog modal-lg">
        <div class="modal-content">
          <div class="modal-header">
            <h5 class="modal-title">
              <i class="bi bi-person-plus me-2" style="color:#3fb950;"></i>
              Benutzer erstellen / aktualisieren
            </h5>
            <button type="button" class="btn-close" :disabled="usersStore.bulkRunning" @click="bulkConfirm.show = false"></button>
          </div>
          <div class="modal-body" style="font-size:0.875rem;">
            <p class="mb-3">
              <strong>{{ usersStore.csvEntries.length }}</strong> Benutzer werden erstellt oder aktualisiert.
            </p>

            <div class="row g-4">
              <div class="col-md-6">
                <div
                  class="alert mb-3 py-2"
                  style="background:rgba(88,166,255,0.08);border:1px solid rgba(88,166,255,0.25);color:#e6edf3;font-size:0.83rem;"
                >
                  <i class="bi bi-info-circle me-1" style="color:#58a6ff;"></i>
                  <span style="font-family:monospace;color:#58a6ff;">{{ upnOrderLabel }}@{{ authStore.tenantDomain || 'domain' }}</span>
                  <div v-if="confirmUpnSample" style="font-family:monospace;color:#8b949e;font-size:0.78rem;margin-top:0.25rem;">
                    z.B. {{ confirmUpnSample }}
                  </div>
                  <div style="color:#8b949e;font-size:0.78rem;margin-top:0.25rem;">
                    Büro = <span style="font-family:monospace;">{{ schoolYearOffice }}</span> für alle CSV-Benutzer ohne eigenes Büro (auch bestehende).
                  </div>
                </div>

                <div class="mb-3">
                  <div class="d-flex align-items-center justify-content-between" style="font-size:0.8rem;color:#8b949e;margin-bottom:0.35rem;">
                    <span>Lizenz</span>
                    <button
                      class="btn btn-link p-0"
                      style="font-size:0.78rem;text-decoration:none;"
                      :disabled="usersStore.licensesLoading"
                      @click="usersStore.fetchLicenses()"
                    >
                      <i class="bi" :class="usersStore.licensesLoading ? 'bi-arrow-repeat spin' : 'bi-arrow-clockwise'"></i>
                      Aktualisieren
                    </button>
                  </div>
                  <select v-model="bulkConfirm.licenseSkuId" class="form-select form-select-sm" :disabled="bulkCreateFieldsDisabled">
                    <option value="">Keine Lizenz zuweisen</option>
                    <option v-for="sku in usersStore.licenses" :key="sku.skuId" :value="sku.skuId">
                      {{ licenseOptionLabel(sku) }}
                    </option>
                  </select>
                  <div v-if="!usersStore.licenses.length" style="font-size:0.78rem;color:#8b949e;margin-top:0.25rem;">
                    Keine Lizenzen geladen.
                  </div>
                  <div v-else-if="selectedLicenseShort" style="font-size:0.78rem;color:#f0883e;margin-top:0.25rem;">
                    Nur noch {{ selectedLicenseFree }} freie Lizenzen für {{ usersStore.csvEntries.length }} Benutzer.
                  </div>
                </div>

                <div class="mb-3">
                  <div style="font-size:0.8rem;color:#8b949e;margin-bottom:0.35rem;">Präfix:</div>
                  <input v-model="bulkConfirm.pwPrefix" type="text" class="form-control form-control-sm" :disabled="bulkCreateFieldsDisabled" />
                  <div style="font-family:monospace;font-size:0.78rem;color:#8b949e;margin-top:0.25rem;">
                    Passwort = {{ bulkConfirm.pwPrefix.trim() || '…' }}.Geburtsdatum
                  </div>
                </div>

                <div class="form-check mb-3">
                  <input class="form-check-input" type="checkbox" v-model="bulkConfirm.forceChange" id="bulkForce" :disabled="bulkCreateFieldsDisabled" />
                  <label class="form-check-label" for="bulkForce" style="font-size:0.83rem;">Passwort bei nächster Anmeldung ändern</label>
                </div>

                <div v-if="csvHasId" class="form-check mb-3">
                  <input class="form-check-input" type="checkbox" v-model="bulkConfirm.setPostalCode" id="bulkSetPlz" />
                  <label class="form-check-label" for="bulkSetPlz" style="font-size:0.83rem;">Schülerkennzahl/bPK-BF als {{ idLabel }} setzen</label>
                  <div style="font-size:0.75rem;color:#8b949e;">Vorgabe BMB/Bildungsportal; gilt für neue und bestehende Benutzer.</div>
                </div>
              </div>
              <div class="col-md-6">
                <div class="form-check mb-3">
                  <input class="form-check-input" type="checkbox" v-model="bulkConfirm.updateDepartment" id="bulkUpdDept" />
                  <label class="form-check-label" for="bulkUpdDept" style="font-size:0.83rem;">{{ klasseLabel }} bestehender Benutzer aktualisieren</label>
                </div>

                <div class="form-check mb-1">
                  <input class="form-check-input" type="checkbox" v-model="bulkConfirm.updateDisplayName" id="bulkUpdDisp" />
                  <label class="form-check-label" for="bulkUpdDisp" style="font-size:0.83rem;">Anzeigename bestehender Benutzer neu setzen („Nachname Vorname“)</label>
                  <div style="font-size:0.75rem;color:#8b949e;">Sonst werden bestehende Benutzer übersprungen. Passwort wird nie geändert.</div>
                </div>

                <div v-if="bulkUpdateMode" class="form-check mb-3">
                  <input class="form-check-input" type="checkbox" v-model="bulkConfirm.createMissing" id="bulkCreateMissing" />
                  <label class="form-check-label" for="bulkCreateMissing" style="font-size:0.83rem;">Nicht vorhandene Benutzer anlegen</label>
                </div>
                <div v-else class="mb-3"></div>

                <div class="mb-3">
                  <div style="font-size:0.8rem;color:#8b949e;margin-bottom:0.35rem;">
                    Gruppen <span v-if="bulkConfirm.groupIds.length">({{ bulkConfirm.groupIds.length }} gewählt)</span>
                  </div>
                  <input
                    v-model="bulkGroupSearch"
                    type="text"
                    class="form-control form-control-sm mb-1"
                    placeholder="Gruppe suchen..."
                    :disabled="groupsStore.loading"
                  />
                  <div v-if="groupsStore.loading" style="font-size:0.78rem;color:#8b949e;">Gruppen werden geladen...</div>
                  <div v-else class="group-picker-list">
                    <label
                      v-for="g in filteredBulkGroups"
                      :key="g.id"
                      class="d-flex align-items-center gap-2 py-1 px-2 group-picker-row"
                      :class="{ 'group-picker-row-active': bulkConfirm.groupIds.includes(g.id) }"
                      style="font-size:0.8rem;"
                    >
                      <input v-model="bulkConfirm.groupIds" type="checkbox" class="form-check-input mt-0" :value="g.id" />
                      <span style="color:#e6edf3;">{{ g.displayName || g.id }}</span>
                    </label>
                    <div v-if="!filteredBulkGroups.length" class="py-2 text-center" style="font-size:0.78rem;color:#8b949e;">Keine Gruppen</div>
                  </div>
                  <div style="font-size:0.75rem;color:#8b949e;margin-top:0.25rem;">Gilt für neu angelegte und aktualisierte Benutzer.</div>
                </div>
              </div>
            </div>
          </div>
          <div class="modal-footer">
            <button
              type="button"
              class="btn btn-secondary btn-sm"
              @click="usersStore.bulkRunning ? cancelRunningPs() : (bulkConfirm.show = false)"
            >
              {{ usersStore.bulkRunning ? 'Stoppen' : 'Abbrechen' }}
            </button>
            <button
              type="button"
              class="btn btn-success btn-sm"
              :disabled="usersStore.bulkRunning || (!bulkCreateFieldsDisabled && !bulkConfirm.pwPrefix.trim())"
              @click="confirmBulkCreate"
            >
              <i class="bi" :class="usersStore.bulkRunning ? 'bi-arrow-repeat spin' : 'bi-play-fill'"></i>
              {{ usersStore.bulkRunning ? 'Läuft...' : 'Bestätigen &amp; starten' }}
            </button>
          </div>
        </div>
      </div>
    </div>
  </div>
</template>

<script setup>
import { ref, computed, reactive, onMounted } from 'vue'
import { useUsersStore } from '../stores/usersStore'
import { useAuthStore } from '../stores/authStore'
import { useUpnOrderStore } from '../stores/upnOrderStore'
import { useGroupsStore } from '../stores/groupsStore'
import PasswordInput from '../components/PasswordInput.vue'
import UpnOrderRadios from '../components/UpnOrderRadios.vue'
import { validatePassword } from '../utils/passwordValidator.js'
import { buildUpn, buildUpnLocal, normalizeForUPN, UPN_ORDER_SURNAME_FIRST } from '../utils/upn.js'
import { humanLicenseLabel } from '../utils/licenseLabel.js'
import { cancelRunningPs } from '../utils/cancelPs'
import { downloadSampleCsv } from '../utils/downloadFile.js'

const usersStore = useUsersStore()
const authStore = useAuthStore()
const upnOrderStore = useUpnOrderStore()
const groupsStore = useGroupsStore()
const sampleCsvUrl = import.meta.env.BASE_URL + 'user-list.csv'

const tab = ref('single')
const pwValid = computed(() => validatePassword(singleForm.newPassword).valid)
const bulkConfirm = reactive({ show: false, licenseSkuId: '', forceChange: true, updateDepartment: false, updateDisplayName: false, setPostalCode: true, createMissing: false, groupIds: [], pwPrefix: 'Pw' })
const bulkGroupSearch = ref('')
// School-year stamp shown in the dialog; must match $schoolYearOffice in update-user-passwords.ps1 (new year from September).
const schoolYearOffice = computed(() => {
  const now = new Date()
  const start = now.getMonth() >= 8 ? now.getFullYear() : now.getFullYear() - 1
  return `SJ ${start}/${String((start + 1) % 100).padStart(2, '0')}`
})
// Static (non-dynamic) groups matching the search; dynamic groups reject manual members.
const filteredBulkGroups = computed(() => {
  const q = bulkGroupSearch.value.trim().toLowerCase()
  return groupsStore.groups.filter((g) => !g.isDynamic && (!q ||
    (g.displayName || '').toLowerCase().includes(q) || (g.mailNickname || '').toLowerCase().includes(q)))
})
// CSV has an ID column (Schülerkennzahl/BPKBF/bPK:BF/ID) → offer writing it to postalCode.
const csvHasId = computed(() => usersStore.csvEntries.some((e) => String(e.id || '').trim()))
// Target field for the CSV Klasse column: 'abteilung' (department) or 'position' (jobTitle).
const klasseAs = ref('abteilung')
const klasseLabel = computed(() => (klasseAs.value === 'position' ? 'Position' : 'Abteilung'))
// Target field for the CSV ID column (Schülerkennzahl/bPK-BF): 'postalCode' or 'position'; Position is exclusive with klasseAs.
const idAs = ref('postalCode')
const idLabel = computed(() => (idAs.value === 'position' ? 'Position' : 'Postleitzahl'))
// Update mode: only existing users are updated unless "createMissing" is checked.
const bulkUpdateMode = computed(() => bulkConfirm.updateDepartment || bulkConfirm.updateDisplayName)
// License/password fields only matter when new users get created.
const bulkCreateFieldsDisabled = computed(() => bulkUpdateMode.value && !bulkConfirm.createMissing)

const upnOrderLabel = computed(() =>
  upnOrderStore.order === UPN_ORDER_SURNAME_FIRST ? 'nachname.vorname' : 'vorname.nachname'
)

// First entry rendered with the currently selected order, as a live example in the confirm dialog.
const confirmUpnSample = computed(() => entryUpn(usersStore.csvEntries[0]))

// Free units of a SKU = prepaid (enabled) minus already consumed.
function licenseFreeUnits(sku) {
  const enabled = Number(sku?.prepaidUnits?.enabled) || 0
  return enabled - (Number(sku?.consumedUnits) || 0)
}

function licenseOptionLabel(sku) {
  return `${humanLicenseLabel(sku?.skuPartNumber)} — ${licenseFreeUnits(sku)} frei (${sku?.skuPartNumber})`
}

const selectedLicense = computed(() =>
  usersStore.licenses.find((s) => s.skuId === bulkConfirm.licenseSkuId) || null
)
const selectedLicenseFree = computed(() => (selectedLicense.value ? licenseFreeUnits(selectedLicense.value) : 0))
const selectedLicenseShort = computed(
  () => !!selectedLicense.value && selectedLicenseFree.value < usersStore.csvEntries.length
)

const singleForm = reactive({
  vorname: '',
  nachname: '',
  abteilung: '',
  officeLocation: '',
  licenseSkuId: '',
  newPassword: '',
  forceChange: true
})

const singlePreview = computed(() => {
  if (!singleForm.vorname || !singleForm.nachname) return { upn: '', displayName: '' }
  const domain = authStore.tenantDomain || '?domain'
  return {
    upn: buildUpn(singleForm.vorname, singleForm.nachname, domain, upnOrderStore.order),
    displayName: `${singleForm.nachname} ${singleForm.vorname}`
  }
})

// Lookup maps over the tenant users for the import preview (UPN, UPN local-part, normalized surname).
const userIndex = computed(() => {
  const byUpn = new Map()
  const byLocal = new Map()
  const bySurname = new Map()
  for (const u of usersStore.users) {
    const upn = String(u.userPrincipalName || '').toLowerCase()
    byUpn.set(upn, u)
    byLocal.set(upn.split('@')[0], u)
    const sn = normalizeForUPN(u.surname)
    if (!sn) continue
    if (!bySurname.has(sn)) bySurname.set(sn, [])
    bySurname.get(sn).push(u)
  }
  return { byUpn, byLocal, bySurname }
})

// Classify each CSV row like the create script does: exact UPN = exists, similar name = unclear, else new.
const entryMatches = computed(() => {
  if (!usersStore.users.length) return []
  const { byUpn, byLocal, bySurname } = userIndex.value
  const domain = authStore.tenantDomain || ''
  return usersStore.csvEntries.map((entry) => {
    const upn = buildUpn(entry.vorname, entry.nachname, domain, upnOrderStore.order).toLowerCase()
    if (!upn) return null
    if (byUpn.has(upn)) return { status: 'exists', user: byUpn.get(upn) }
    const vn = normalizeForUPN(entry.vorname)
    const similar = byLocal.get(upn.split('@')[0]) || (bySurname.get(normalizeForUPN(entry.nachname)) || []).find((u) => {
      const fn = normalizeForUPN(u.givenName)
      return fn && (fn.startsWith(vn) || vn.startsWith(fn))
    })
    return similar ? { status: 'unclear', user: similar } : { status: 'new' }
  })
})

const matchCounts = computed(() => {
  const c = { new: 0, exists: 0, unclear: 0 }
  for (const m of entryMatches.value) if (m) c[m.status]++
  return c
})

function entryLocalPart(entry) {
  return buildUpnLocal(entry?.vornameNormalized, entry?.nachnameNormalized, upnOrderStore.order)
}

function entryUpn(entry) {
  const domain = authStore.tenantDomain || ''
  const local = entryLocalPart(entry)
  if (!local || !domain) return ''
  return `${local}@${domain}`
}

function entryError(entry) {
  const upn = entryUpn(entry)
  return upn ? (usersStore.failedUserDetails?.[upn] || '') : ''
}

async function createSingleUser() {
  usersStore.bulkLogs = []
  usersStore.failedUsers = []
  usersStore.failedUserDetails = {}
  const vn = normalizeForUPN(singleForm.vorname)
  const nn = normalizeForUPN(singleForm.nachname)
  usersStore.csvEntries = [{
    vorname: singleForm.vorname,
    nachname: singleForm.nachname,
    vornameNormalized: vn,
    nachnameNormalized: nn,
    abteilung: singleForm.abteilung,
    officeLocation: singleForm.officeLocation,
    newPassword: singleForm.newPassword,
    forceChange: singleForm.forceChange
  }]
  await usersStore.runBulkCreate(singleForm.licenseSkuId)
  const upn = buildUpn(singleForm.vorname, singleForm.nachname, authStore.tenantDomain || '', upnOrderStore.order)
  const err = usersStore.failedUserDetails?.[upn]
  if (err) authStore.showToast(err, 'error')
  else {
    authStore.showToast('Benutzer erstellt', 'success')
    singleForm.vorname = ''
    singleForm.nachname = ''
    singleForm.newPassword = ''
    singleForm.abteilung = ''
    singleForm.officeLocation = ''
  }
  usersStore.csvEntries = []
}

async function importCsv() {
  await usersStore.importCsv()
  // Only Vorname/Nachname/Passwort/Abteilung are taken from the CSV; type and
  // password-change policy are set globally in the confirm dialog.
  for (const entry of usersStore.csvEntries) {
    delete entry.userType
    delete entry.forceChange
  }
  if (usersStore.csvEntries.length) tab.value = 'csv'
  if (usersStore.csvEntries.length && !usersStore.users.length) usersStore.fetchUsers()
}

function addEmptyRow() {
  usersStore.csvEntries.push({
    vorname: '',
    nachname: '',
    vornameNormalized: '',
    nachnameNormalized: '',
    abteilung: '',
    officeLocation: '',
    geburtsdatum: ''
  })
}

async function openBulkConfirm() {
  if (!usersStore.csvEntries.length) return
  bulkConfirm.show = true
  if (!groupsStore.groups.length && !groupsStore.loading) groupsStore.fetchGroupsDetail()
  if (!usersStore.licenses.length) await usersStore.fetchLicenses()
}

onMounted(() => {
  if (!usersStore.licenses.length) usersStore.fetchLicenses()
  if (usersStore.csvEntries.length && !usersStore.users.length) usersStore.fetchUsers()
})

async function confirmBulkCreate() {
  if (!usersStore.csvEntries.length) return
  // Password-change policy and prefix are chosen once in this dialog; password = Präfix.Geburtsdatum.
  for (const entry of usersStore.csvEntries) {
    entry.forceChange = bulkConfirm.forceChange
    entry.newPassword = entry.geburtsdatum ? `${bulkConfirm.pwPrefix.trim()}.${entry.geburtsdatum.trim()}` : ''
  }
  usersStore.bulkLogs = []
  usersStore.failedUsers = []
  usersStore.failedUserDetails = {}
  await usersStore.runBulkCreate(bulkConfirm.licenseSkuId, {
    klasseAs: klasseAs.value,
    updateDepartment: bulkConfirm.updateDepartment,
    updateDisplayName: bulkConfirm.updateDisplayName,
    idTarget: csvHasId.value && bulkConfirm.setPostalCode ? (idAs.value === 'position' ? 'JobTitle' : 'PostalCode') : '',
    skipCreate: bulkCreateFieldsDisabled.value,
    groupIds: bulkConfirm.groupIds
  })
  bulkConfirm.show = false
}
</script>

<style scoped>
/* CSV import options: labels left, radio groups share the same column widths. */
.csv-opts {
  display: grid;
  grid-template-columns: max-content max-content;
  gap: 0.4rem 0.75rem;
  align-items: center;
  font-size: 0.8rem;
}
.csv-opts-label { color: #8b949e; }
.csv-opts :deep([role="radiogroup"]) {
  display: grid !important;
  grid-template-columns: 3rem 10rem max-content;
  gap: 0 0.5rem !important; /* same gap for both groups (UpnOrderRadios brings gap-2) */
  align-items: center;
}
.group-picker-list { max-height: 180px; overflow: auto; border: 1px solid #30363d; border-radius: 6px; background: rgba(0, 0, 0, 0.12); }
.group-picker-row { cursor: pointer; border-bottom: 1px solid rgba(48, 54, 61, 0.55); margin: 0; }
.group-picker-row:hover { background: rgba(88, 166, 255, 0.06); }
.group-picker-row-active { background: rgba(88, 166, 255, 0.12); }
.spin { animation: spin 1s linear infinite; }
@keyframes spin { to { transform: rotate(360deg); } }
.row-has-error { background: rgba(248,81,73,0.06); }
</style>
