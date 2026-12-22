import { spawnSync } from 'node:child_process';
import { mkdtempSync, readdirSync, readFileSync, writeFileSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { basename, join } from 'node:path';

// The media server (Plex and request server) suites: each loads only what it tests, the shared
// checks, and fakes for the device-only seams (registry, network, files, nodes).
const mediaModel = ['source/MediaServerModel.brs', 'source/MediaServerKeys.brs', 'source/MediaServerEmby.brs', 'source/MediaServerJellyfin.brs', 'source/MediaServerStream.brs', 'source/MediaServerTogether.brs', 'source/ProfilePlex.brs', 'source/MediaServerStore.brs', 'source/MediaServerLists.brs', 'source/MediaServerLibrary.brs', 'source/MediaServerLetters.brs', 'source/MediaServerWatch.brs', 'source/MediaServerTitle.brs', 'source/MediaServerSetup.brs', 'source/MediaServerRules.brs', 'source/MediaServerArt.brs', 'source/MediaServerProbe.brs'];
const mediaSupport = ['source/DispatcharrModel.brs', 'tests/support/MediaServerTestSupport.brs', 'tests/support/MediaServerFakeRegistry.brs'];
const mediaTask = ['source/TaskSupport.brs', 'source/DispatcharrSyncKey.brs', 'source/VodModel.brs', 'source/XtreamModel.brs', 'components/MediaServerTask.brs', 'components/MediaServerEmbyTask.brs', 'components/MediaServerEmbyLibrary.brs', 'components/MediaServerReports.brs', 'components/MediaServerPlaylistCopy.brs', 'source/XtreamVodModel.brs', 'source/VodSeriesLoader.brs', 'components/MediaXtreamIndex.brs', 'components/MediaLetterJump.brs', 'components/MediaServerArtFetch.brs', 'components/MediaPlaylistBatch.brs', 'tests/support/MediaServerFakeHttp.brs'];
const mediaNavigation = ['source/TaskSupport.brs', 'components/VodDeepLinkNavigation.brs', 'components/MediaServerNavigation.brs', 'components/MediaServerSetupNavigation.brs', 'components/MediaServerPlayback.brs', 'tests/support/MediaServerFakeNodes.brs'];
// The Library screen over the real library reads: its suite has its own servers and runs the tasks
// the screen starts, so what makes the task, draws the cards and header buttons or repeats a task function is left out.
const mediaHub = ['source/TaskSupport.brs', 'source/VodModel.brs', 'source/XtreamModel.brs', 'components/MediaServerTask.brs', 'components/MediaServerEmbyTask.brs', 'components/MediaServerEmbyLibrary.brs', 'components/MediaServerPlaylistCopy.brs', 'components/MediaServerHubPlay.brs', 'source/XtreamVodModel.brs', 'source/VodSeriesLoader.brs', 'components/MediaXtreamIndex.brs', 'components/MediaLetterJump.brs', { file: 'components/MediaHub.brs', without: ['init', 'runTask', 'requestsOn', 'cardNode'] }, { file: 'components/MediaHubCategories.brs', without: ['drawLibBar', 'drawGenres'] }, 'tests/support/MediaHubScreen.brs'];
const mediaSuites = {
  MediaServerPrimitives: [],
  MediaServerParsers: [],
  MediaServerSharedCases: [],
  MediaServerStore: [],
  MediaServerSeveral: [],
  MediaServerEmby: [],
  MediaServerWatch: [],
  MediaServerCatalog: [],
  MediaServerTask: mediaTask,
  MediaServerTaskBrowse: mediaTask,
  MediaServerEmbyTask: mediaTask,
  MediaServerJellyfin: mediaTask,
  MediaServerMixes: [...mediaTask, 'tests/support/MediaServerHomes.brs'],
  MediaServerLibraryMixes: [...mediaTask, 'tests/support/MediaServerHomes.brs'],
  MediaServerEmbyLibrary: mediaTask,
  MediaServerReports: mediaTask,
  MediaServerPlaylistCopy: mediaTask,
  MediaServerHubPlay: ['components/MediaServerHubPlay.brs'],
  MediaServerNavigation: mediaNavigation,
  MediaServerSetupNavigation: mediaNavigation,
  MediaServerHubReads: ['source/TaskSupport.brs', 'components/MediaHub.brs', 'tests/support/MediaServerFakeNodes.brs'],
  MediaServerEmbyHub: [...mediaNavigation, 'components/MediaServerEmbyHub.brs'],
  MediaHubLibrary: mediaHub,
  MediaHubLetters: mediaHub,
  MediaHubLetterSources: mediaHub,
  MediaHubLetterFailures: mediaHub,
  MediaHubLetterEmby: mediaHub,
  MediaHubLetterEmbyAlone: mediaHub,
  MediaHubLetterJellyfin: mediaHub,
  MediaHubLetterRules: mediaHub,
  MediaHubSeason: ['components/MediaServerHubPlay.brs', 'components/MediaHubTitle.brs'],
  MediaHubServerTitle: ['components/MediaServerHubPlay.brs', { file: 'components/MediaHubTitle.brs', without: ['play'] }],
};

// What loading live TV costs and how it grows (docs/Performance.md). The three loaders run together
// over the real paging, so each leaves out its own init, and paging its device-only request.
const performanceModel = ['source/DispatcharrModel.brs', 'source/GuideModel.brs', 'source/M3uModel.brs', 'source/XmltvModel.brs', 'source/XtreamModel.brs'];
const performanceSuites = {
  PerformanceLoads: ['source/TaskSupport.brs', 'source/VodModel.brs', 'source/XtreamVodModel.brs', 'source/ChannelProfileModel.brs', { file: 'source/MetadataCacheModel.brs', without: ['metadataCacheDigest'] }, 'source/HttpPolicy.brs', 'source/RequestGateModel.brs', 'source/RequestGateClient.brs', 'source/PreferenceModel.brs', { file: 'source/DispatcharrHttp.brs', without: ['requestJson'] }, { file: 'components/DispatcharrTask.brs', without: ['init'] }, { file: 'components/XtreamTask.brs', without: ['init'] }, { file: 'components/GuideTask.brs', without: ['init'] }, 'components/XmltvGuideTask.brs'],
  PerformanceGrowth: [],
};

// A component file without the named subs and functions, for a suite that has its own.
function withoutParts({ file, without }) {
  let text = readFileSync(file, 'utf8');
  for (const name of without) {
    const cut = text.replace(new RegExp(`^(sub|function) ${name}\\([\\s\\S]*?^end \\1\\r?\\n`, 'm'), '');
    if (cut === text) throw new Error(`${file} has no ${name}`);
    text = cut;
  }
  const out = join(mkdtempSync(join(tmpdir(), 'aeriotv-media-')), basename(file));
  writeFileSync(out, text);
  return out;
}

// tests/fixtures/media-server/*.json and its server folders as one BrightScript function, so the JSON
// stays the only source: msFixtureText("sync-cases") and msFixtureText("emby/user") return a file's text.
let mediaFixtureFile;
function mediaFixtures() {
  if (mediaFixtureFile) return mediaFixtureFile;
  const folder = 'tests/fixtures/media-server';
  const lines = ['function msFixtureText(name as string) as string'];
  const files = readdirSync(folder, { recursive: true }).map((name) => name.replaceAll('\\', '/'));
  for (const file of files.filter((name) => name.endsWith('.json')).sort()) {
    const text = JSON.stringify(JSON.parse(readFileSync(join(folder, file), 'utf8')));
    lines.push(`    if name = "${file.slice(0, -5)}" then return "${text.replaceAll('"', '""')}"`);
  }
  lines.push('    print "Unknown fixture: "; name', '    stop', '    return ""', 'end function', '');
  mediaFixtureFile = join(mkdtempSync(join(tmpdir(), 'aeriotv-media-')), 'MediaServerFixtures.brs');
  writeFileSync(mediaFixtureFile, lines.join('\n'));
  return mediaFixtureFile;
}

function mediaArgs(suite) {
  return ['node_modules/brs/bin/cli.js', '--root', 'tests/unit-root', ...mediaSupport, ...mediaModel, ...mediaSuites[suite].map((entry) => (typeof entry === 'string' ? entry : withoutParts(entry))), mediaFixtures(), `tests/${suite}.test.brs`];
}

function performanceArgs(suite) {
  return ['node_modules/brs/bin/cli.js', '--root', 'tests/unit-root', ...performanceModel, ...performanceSuites[suite].map((entry) => (typeof entry === 'string' ? entry : withoutParts(entry))), `tests/${suite}.test.brs`];
}

const suites = ['DispatcharrModel', 'GuideModel', 'XmltvModel', 'M3uModel', 'XtreamModel', 'XtreamVodModel', 'XtreamArchiveModel', 'XtreamTask', 'XtreamVodTask', 'SceneUi', 'AerioSurface', 'RemoteHints', 'TaskSupport', 'PlaybackModel', 'NowNextModel', 'PreferenceModel', 'ConnectionStore', 'ConnectionNavigation', 'ConnectionAuthTask', 'CapabilityModel', 'ProgramSearchModel', 'GuideUnifiedSearch', 'PlayerLifecycle', 'VideoGeometry', 'StreamSourceTask', 'GuideSettingsModel', 'ReminderModel', 'GuideMenu', 'LogoCache', 'VideoInput', 'GuideInput', 'GroupInput', 'PlayerOkHold', 'PlayerRemoteInput', 'GuideRemoteInput', 'StartupRecovery', 'AacStartup', 'CapabilityTask', 'PlayerOptionsInput', 'MetadataCacheModel', 'HttpPolicy', 'DvrRecordingModel', 'DvrPresentationModel', 'DvrNavigation', 'DvrView', 'GuideTaskCache', 'GuideMappingFallback', 'MappingTask', 'MappingDetailModel', 'LiveRecovery', 'PlaybackFailure', 'MediaSessionModel', 'VodModel', 'VodState', 'VodSeriesTarget', 'VodSeriesTask', 'CatchupModel', 'DiagnosticModel', 'OnDemandPlayer', 'RecordingSeekModel', 'ArchiveController', 'VodSeriesLoader', 'NavigationModel', 'DescriptionModel', 'VodDescriptionInput', 'SettingsModel', 'PlayerInfoClock', 'TmdbModel', 'TmdbTask', 'VodShelfTask', 'RemoteMapModel', 'SettingsRail', 'SettingsHubInput'];
suites.unshift('LaunchModel');
suites.unshift('MediaServerModel');
suites.unshift('VodDeepLinkNavigation');
suites.unshift('PhoneSetupModel');
suites.unshift('PhoneSetupEntropy');
suites.unshift('PhoneSetupTransport');
suites.unshift('PhoneSetupMdns');
suites.unshift('PhoneSetupApplyModel');
suites.unshift('PhoneSetupCancellation');
suites.unshift('PhoneSetupStore');
suites.unshift('PhoneSetupNavigation');
suites.unshift('PhoneSetupAutoAdd');
suites.unshift('PillListItem');
suites.unshift('GuideEmptyState');
suites.unshift('UiAuditLibraryData');
suites.unshift('UiAuditFixtureTask');
suites.unshift('RecentHistory');
suites.unshift('GuideHistory', 'BrowserHistory');
suites.unshift('RokuAuthModel');
suites.unshift('HttpTransport');
suites.unshift('StrictJson');
suites.unshift('UserProfilePin');
suites.unshift('UserProfileModel');
suites.unshift('UserProfileAvatar');
suites.unshift('UserProfileLifecycle');
suites.unshift('UserProfilePicker');
suites.unshift('ProfilePickerInputNavigation');
suites.unshift('ProfilePickerNavigation');
suites.unshift('UserProfileForget');
suites.unshift('UserProfileNavigation');
suites.unshift('UserProfileRemoval');
suites.unshift('ProfileSwitcherNavigation');
suites.unshift('UserProfileServerAdmin');
suites.unshift('ProfileServerAdminTask');
suites.unshift('ProfileServerAdminNavigation');
suites.unshift('PhoneSetupProfiles');
suites.unshift('PhoneSetupProfileVerifyTask');
suites.unshift('PhoneSetupOnboarding');
suites.unshift('DispatcharrSyncMapping');
suites.unshift('RequestGateModel');
suites.unshift('RequestGateOwnCredential');
suites.unshift('RequestGateTask');
suites.unshift('RequestGateNavigation');
suites.unshift('RequestGateRenderer');
suites.unshift('ProgramDetailRecovery');
suites.unshift('UserProfileScope');
suites.unshift('UserProfileScopeStore');
suites.unshift('UserProfilePreferenceNavigation');
suites.unshift('UserViewGuards');
suites.unshift('DispatcharrSyncKey');
suites.unshift('DispatcharrSyncReadTask');
suites.unshift('DispatcharrSyncRoster');
suites.unshift('DispatcharrSyncEnvelope');
suites.unshift('DispatcharrSyncMerge');
suites.unshift('DispatcharrSyncPullStore');
suites.unshift('UserProfilePinPolicy');
suites.unshift('ProfilePinNavigation');
suites.unshift('DirectionsPinPad');
suites.unshift('ProfileRosterNavigation');
suites.unshift('UserProfileRuntime');
suites.unshift('UserProfileCredential');
suites.unshift('UserProfileManagementPolicy');
suites.unshift('ProfileAdultPinNavigation');
suites.unshift('ProfileManagementNavigation');
suites.unshift('UserProfileSwitch');
suites.unshift('UserProfileChildAccess');
suites.unshift('UserProfileChildRejectedPrompt');
suites.unshift('UserProfileChildActivation');
suites.unshift('ProfileSwitchNavigation');
suites.unshift('SettingsChildModel');
suites.unshift('SettingsChildNavigation');
suites.unshift('ProfileSetupFence');
suites.unshift('UserProfileOwnSignIn');
suites.unshift('UserProfileChildOwnSignIn');
suites.unshift('ProfileOwnSignInNavigation');
suites.unshift('ProfileSetupCredentialNavigation');
suites.unshift('ProfileRefreshNavigation', 'DvrSettlementNavigation', 'SubmittedRecordingPermit');
suites.unshift('LineupHistoryReconciliation');
suites.unshift('GuideRefreshPreferences');
suites.unshift('GuideFavoriteRetention');
suites.unshift('ProfileSwitchRecordingSettlement');
suites.unshift('ProfileSwitchRollbackProtection');
suites.unshift('DispatcharrSyncSwitchRoster');
suites.unshift('DispatcharrSyncUnavailableChildRoster');
suites.unshift('DispatcharrSyncReadAuthority');
suites.unshift('DispatcharrSyncSwitchRosterStore');
suites.unshift('ProfileSwitchRosterNavigation');
suites.unshift('ProfileSwitchRosterAdoption');
suites.unshift('ProfileChildUnavailableNavigation');
suites.unshift('ProfileChildRejectedNavigation');
suites.unshift('UserProfileAddressPolicy');
suites.unshift('UserProfileAddressStore');
suites.unshift('UserProfileDefaultReplacement');
suites.unshift('UserProfileLiveDefault');
suites.unshift('UserProfileStore');
suites.unshift('StartupBeaconModel');
suites.unshift('ColdLivePlayback');
suites.splice(suites.indexOf('GuideUnifiedSearch'), 0, 'ProgramSearchView');
suites.push('DispatcharrSyncWriteBody');
suites.push('DispatcharrSyncRosterWrite');
suites.push('DispatcharrSyncWriteTask');
suites.push('DispatcharrSyncAckStore');
suites.push('DispatcharrSyncSchedule');
suites.push('DispatcharrSyncPolicy');
suites.push('NetworkStatus');
suites.push('DispatcharrSyncSettingsStore');
suites.push('CatchupTask');
suites.push('VodPlaybackSupport');
suites.push('XtreamGuideOverride');
suites.push('PlayerControls');
suites.push('MemoryCleanup');
suites.push('RadioPresentation');
suites.push('GuideRecordingMarks');
suites.push(...Object.keys(performanceSuites));
suites.push(...Object.keys(mediaSuites));
// --performance runs the performance suites only.
// --media runs the media server suites only, with the existing model suite first.
const requested = process.argv.slice(2).flatMap((name) => (name === '--media' ? ['MediaServerModel', ...Object.keys(mediaSuites)] : name === '--performance' ? Object.keys(performanceSuites) : [name]));
for (const name of requested) {
  if (!suites.includes(name)) throw new Error(`Unknown suite: ${name}`);
}
for (const name of requested.length ? requested : suites) {
  const suite = name === 'ColdLivePlayback' ? 'PlayerLifecycle' : name;
  const args = mediaSuites[suite] ? mediaArgs(suite) : performanceSuites[suite] ? performanceArgs(suite) : [
    'node_modules/brs/bin/cli.js', '--root', 'tests/unit-root',
    'source/DispatcharrModel.brs', 'source/GuideModel.brs', 'source/GuideRecordingMarks.brs', ...(suite === 'MemoryCleanup' ? [] : ['source/SceneUi.brs']), 'source/TaskSupport.brs',
    'components/VodDeepLinkNavigation.brs', 'components/ColdPlayback.brs',
    ...(suite === 'ProgramDetailRecovery' ? ['components/ProgramDetailTask.brs'] : []),
    ...(['LaunchModel', 'VodSeriesTask', 'PlayerLifecycle', 'VodDeepLinkNavigation'].includes(suite) ? ['source/LaunchModel.brs'] : []),
    ...(suite === 'VodDeepLinkNavigation' ? ['components/MediaNavigation.brs', 'components/UserProfileNavigation.brs', 'source/UserProfileScope.brs', 'source/ConnectionStoreModel.brs', 'source/UserProfileModel.brs', 'source/UserProfileLifecycle.brs', 'source/UserProfileCredential.brs', 'source/UserProfilePin.brs', 'source/UserProfileAvatar.brs', 'source/UserProfileStore.brs', 'source/StrictJson.brs'] : []),
    ...(suite === 'ProfilePickerInputNavigation' ? ['components/UserProfilePicker.brs', 'source/UserProfilePickerInput.brs', 'source/UserProfileAvatar.brs'] : []),
    ...(suite === 'ProfilePickerNavigation' ? ['components/ProfilePickerNavigation.brs', 'components/ProfilePickerManagementNavigation.brs', 'components/UserProfileNavigation.brs', 'source/LaunchModel.brs', 'source/UserProfilePicker.brs', 'source/UserProfilePickerInput.brs', 'source/UserProfileStartupSelection.brs', 'source/UserProfileSwitch.brs', 'source/UserProfileScope.brs', 'source/UserProfileCredential.brs', 'source/UserProfileAddressPolicy.brs', 'source/StrictJson.brs', 'source/DispatcharrSyncKey.brs', 'source/DispatcharrSyncRoster.brs', 'source/DispatcharrSyncMerge.brs'] : []),
    ...(suite === 'UserProfileSwitch' ? ['source/UserProfileStartupSelection.brs', 'source/DispatcharrSyncKey.brs', 'source/DispatcharrSyncRoster.brs', 'source/DispatcharrSyncMerge.brs'] : []),
    ...(suite === 'UserProfilePicker' ? ['source/UserProfilePicker.brs', 'source/UserProfilePickerInput.brs', 'source/UserProfileModel.brs', 'source/UserProfileStore.brs', 'source/UserProfileLifecycle.brs', 'source/UserProfileAvatar.brs', 'source/UserProfilePin.brs', 'source/ConnectionStoreModel.brs'] : []),
    ...(suite === 'PillListItem' ? ['components/AerioPillListItem.brs'] : []),
    ...(suite === 'GuideEmptyState' ? ['components/GuideView.brs', 'components/GuideSettings.brs'] : []),
    ...(suite === 'UiAuditLibraryData' ? ['tests/native/UiAuditLibraryData.brs', 'tests/native/UiAuditGuideData.brs'] : []),
    ...(suite === 'UiAuditFixtureTask' ? ['tests/native/UiAuditLibraryData.brs', 'tests/native/UiAuditFixtureTask.brs'] : []),
    ...(suite === 'PhoneSetupModel' ? ['source/PhoneSetupModel.brs'] : []),
    ...(suite === 'PhoneSetupApplyModel' ? ['source/PhoneSetupModel.brs', 'source/PhoneSetupApplyModel.brs'] : []),
    ...(suite === 'PhoneSetupCancellation' ? ['components/PhoneSetupTask.brs'] : []),
    ...(suite === 'PhoneSetupMdns' ? ['source/PhoneSetupMdns.brs'] : []),
    ...(suite === 'PhoneSetupStore' ? ['source/PhoneSetupStore.brs'] : []),
    ...(['PhoneSetupNavigation', 'PhoneSetupAutoAdd'].includes(suite) ? ['source/PhoneSetupModel.brs', 'source/PhoneSetupApplyModel.brs', 'components/PhoneSetupNavigation.brs'] : []),
    ...(suite === 'PhoneSetupAutoAdd' ? ['source/PhoneSetupStore.brs'] : []),
    ...(suite === 'PhoneSetupTransport' ? ['source/PhoneSetupModel.brs', 'source/PhoneSetupTransport.brs', 'source/PhoneSetupLink.brs'] : []),
    ...(suite === 'GuideHistory' ? ['components/GuideView.brs', 'components/GuideSettings.brs'] : []),
    ...(suite === 'BrowserHistory' ? ['components/ChannelBrowser.brs'] : []),
    ...(suite === 'RokuAuthModel' ? ['source/RokuAuthModel.brs'] : []),
    ...(suite === 'PhoneSetupEntropy' ? ['source/PhoneSetupEntropy.brs'] : []),
    ...(['XmltvModel', 'GuideTaskCache', 'XtreamGuideOverride'].includes(suite) ? ['source/XmltvModel.brs'] : []),
    ...(['PhoneSetupApplyModel', 'M3uModel', 'PlayerLifecycle', 'ConnectionNavigation', 'XtreamGuideOverride'].includes(suite) ? ['source/M3uModel.brs'] : []),
    ...(['PhoneSetupApplyModel', 'XtreamModel', 'XtreamVodModel', 'XtreamArchiveModel', 'XtreamTask', 'XtreamVodTask', 'PlayerLifecycle', 'ConnectionNavigation', 'ArchiveController'].includes(suite) ? ['source/XtreamModel.brs'] : []),
    ...(['XtreamArchiveModel', 'PlayerLifecycle', 'ConnectionNavigation', 'ArchiveController'].includes(suite) ? ['source/XtreamArchiveModel.brs'] : []),
    ...(['XtreamVodModel', 'XtreamVodTask', 'XtreamTask', 'PlayerLifecycle'].includes(suite) ? ['source/XtreamVodModel.brs'] : []),
    'source/PlaybackModel.brs',
    ...(suite === 'RemoteHints' ? ['components/RemoteHints.brs'] : []),
    ...(suite === 'AerioSurface' ? ['components/AerioSurface.brs'] : []),
    'source/NowNextModel.brs',
    'source/StartupBeaconModel.brs',
    'source/RemoteMapModel.brs', 'source/SkipIntervals.brs', 'source/PreferenceModel.brs', 'source/VodDisplayScale.brs',
    'components/RecentHistoryNavigation.brs',
    ...(suite === 'ConnectionAuthTask' ? ['source/ChannelProfileModel.brs'] : []),
    ...(['PhoneSetupStore', 'PhoneSetupApplyModel', 'PhoneSetupAutoAdd', 'PhoneSetupNavigation', 'ConnectionStore', 'ConnectionNavigation', 'PlayerLifecycle', 'ArchiveController'].includes(suite) ? ['source/ConnectionStoreModel.brs'] : []),
    'source/CapabilityModel.brs',
    'source/ProgramSearchModel.brs',
    'source/VideoGeometry.brs',
    'source/GuideSettingsModel.brs', 'source/GuideDayOptions.brs', 'source/GuideLogoSize.brs',
    'source/ReminderModel.brs',
    ...(['TmdbTask', 'VodShelfTask', 'VodSeriesTask', 'XtreamTask', 'XtreamVodTask', 'ConnectionAuthTask', 'XtreamGuideOverride', 'VodPlaybackSupport'].includes(suite) ? [] : ['source/MetadataCacheModel.brs']),
    'source/HttpPolicy.brs',
    'source/RequestGateModel.brs', ...(['PhoneSetupNavigation', 'ProfileSetupCredentialNavigation', 'ProfileSwitchRollbackProtection', 'DispatcharrSyncSwitchRosterStore', 'DispatcharrSyncWriteTask', 'DispatcharrSyncAckStore', 'DispatcharrSyncSettingsStore'].includes(suite) ? [] : ['source/RequestGateClient.brs']), ...(['ProfileSwitchRollbackProtection', 'DispatcharrSyncSwitchRosterStore', 'DispatcharrSyncAckStore'].includes(suite) ? [] : ['source/RequestGateRenderer.brs']),
    ...(['ProfileSetupCredentialNavigation', 'ConnectionNavigation', 'PlayerLifecycle'].includes(suite) ? ['components/ProfileSetupCredentialNavigation.brs'] : []),
    ...(['ProfileRefreshNavigation', 'PlayerLifecycle'].includes(suite) ? ['components/ProfileRefreshNavigation.brs'] : []),
    ...(suite === 'GuideRefreshPreferences' ? ['components/GuideSettings.brs'] : []),
    ...(['DvrSettlementNavigation', 'ConnectionNavigation', 'PlayerLifecycle'].includes(suite) ? ['components/DvrSettlementNavigation.brs'] : []),
    ...(suite === 'ConnectionNavigation' ? ['components/RequestGateNavigation.brs'] : []),
    ...(suite === 'RequestGateNavigation' ? ['components/RequestGateNavigation.brs', 'source/ConnectionStoreModel.brs'] : []),
    ...(suite === 'RequestGateTask' ? ['components/RequestGateTask.brs'] : []),
    ...(suite === 'UserProfileScope' ? ['source/UserProfileScope.brs', 'source/UserProfileModel.brs', 'source/ConnectionStoreModel.brs'] : []),
    ...(['UserProfileScopeStore', 'UserProfilePreferenceNavigation'].includes(suite) ? ['source/StrictJson.brs', 'source/UserProfileScope.brs', 'source/UserProfileScopeStore.brs', 'source/UserProfileModel.brs', 'source/UserProfileStore.brs', 'source/UserProfileLifecycle.brs', 'source/UserProfileAvatar.brs', 'source/UserProfilePin.brs', 'source/ConnectionStoreModel.brs'] : []),
    ...(suite === 'UserProfilePreferenceNavigation' ? ['components/UserProfilePreferenceNavigation.brs'] : []),
    ...(suite === 'UserViewGuards' ? ['components/MediaNavigation.brs'] : []),
    ...(suite === 'VodPlaybackSupport' ? ['components/MediaNavigation.brs'] : []),
    ...(suite === 'DispatcharrSyncKey' ? ['source/DispatcharrSyncKey.brs'] : []),
    ...(['DispatcharrSyncReadTask', 'DispatcharrSyncReadAuthority', 'DispatcharrSyncEnvelope'].includes(suite) ? ['source/DispatcharrSyncKey.brs', 'source/DispatcharrSyncEnvelope.brs', 'source/DispatcharrSyncRoster.brs', 'source/UserProfilePin.brs', 'source/UserProfileAvatar.brs'] : []),
    ...(['DispatcharrSyncReadTask', 'DispatcharrSyncReadAuthority'].includes(suite) ? ['components/DispatcharrSyncReadTask.brs'] : []),
    ...(suite === 'DispatcharrSyncRoster' ? ['source/DispatcharrSyncKey.brs', 'source/DispatcharrSyncRoster.brs', 'source/UserProfilePin.brs', 'source/UserProfileAvatar.brs'] : []),
    ...(['DispatcharrSyncMerge', 'DispatcharrSyncPullStore'].includes(suite) ? ['source/DispatcharrSyncKey.brs', 'source/DispatcharrSyncRoster.brs', 'source/DispatcharrSyncMerge.brs', 'source/UserProfileModel.brs', 'source/UserProfileStore.brs', 'source/UserProfileLifecycle.brs', 'source/UserProfilePin.brs', 'source/UserProfileAvatar.brs', 'source/ConnectionStoreModel.brs'] : []),
    ...(suite === 'DispatcharrSyncPullStore' ? ['source/DispatcharrSyncPullStore.brs', 'source/UserProfileScope.brs', 'source/StrictJson.brs'] : []),
    ...(suite === 'DispatcharrSyncWriteBody' ? ['source/DispatcharrSyncWriteBody.brs', 'source/DispatcharrSyncEnvelope.brs', 'source/DispatcharrSyncKey.brs', 'source/DispatcharrSyncRoster.brs', 'source/UserProfilePin.brs', 'source/UserProfileAvatar.brs', 'source/StrictJson.brs'] : []),
    ...(suite === 'DispatcharrSyncRosterWrite' ? ['source/DispatcharrSyncRosterWrite.brs', 'source/DispatcharrSyncKey.brs', 'source/DispatcharrSyncRoster.brs', 'source/DispatcharrSyncMerge.brs', 'source/UserProfileModel.brs', 'source/UserProfileStore.brs', 'source/UserProfileLifecycle.brs', 'source/ConnectionStoreModel.brs', 'source/UserProfilePin.brs', 'source/UserProfileAvatar.brs', 'source/StrictJson.brs'] : []),
    ...(suite === 'DispatcharrSyncWriteTask' ? ['components/DispatcharrSyncWriteTask.brs', 'source/DispatcharrSyncPolicy.brs', 'source/DispatcharrSyncSchedule.brs', 'source/DispatcharrSyncKey.brs', 'source/DispatcharrSyncRoster.brs', 'source/DispatcharrSyncEnvelope.brs', 'source/UserProfileScope.brs', 'source/UserProfileCredential.brs', 'source/UserProfileModel.brs', 'source/UserProfileStore.brs', 'source/UserProfileLifecycle.brs', 'source/ConnectionStoreModel.brs', 'source/UserProfilePin.brs', 'source/UserProfileAvatar.brs'] : []),
    ...(suite === 'DispatcharrSyncSchedule' ? ['source/DispatcharrSyncSchedule.brs', 'source/UserProfileScope.brs', 'source/UserProfileModel.brs', 'source/UserProfilePin.brs', 'source/UserProfileAvatar.brs', 'source/ConnectionStoreModel.brs'] : []),
    ...(suite === 'DispatcharrSyncPolicy' ? ['source/DispatcharrSyncPolicy.brs'] : []),
    ...(suite === 'NetworkStatus' ? ['source/NetworkStatus.brs'] : []),
    ...(suite === 'DispatcharrSyncSettingsStore' ? ['source/DispatcharrSyncSettingsStore.brs', 'components/ProfileSyncSettingsNavigation.brs', 'source/UserProfileScope.brs', 'source/UserProfileCredential.brs', 'source/UserProfileModel.brs', 'source/UserProfileStore.brs', 'source/UserProfileLifecycle.brs', 'source/ConnectionStoreModel.brs', 'source/UserProfilePin.brs', 'source/UserProfileAvatar.brs', 'source/StrictJson.brs'] : []),
    ...(suite === 'DispatcharrSyncAckStore' ? ['source/DispatcharrSyncAckStore.brs', 'source/DispatcharrSyncSchedule.brs', 'components/ProfileSyncSessionNavigation.brs', 'components/ProfileSyncNavigation.brs', 'source/DispatcharrSyncKey.brs', 'source/DispatcharrSyncRoster.brs', 'source/DispatcharrSyncMerge.brs', 'source/DispatcharrSyncPullStore.brs', 'source/DispatcharrSyncSwitchRosterStore.brs', 'source/UserProfileRetirement.brs', 'source/UserProfileScope.brs', 'source/UserProfileCredential.brs', 'source/UserProfileModel.brs', 'source/UserProfileStore.brs', 'source/UserProfileLifecycle.brs', 'source/ConnectionStoreModel.brs', 'source/UserProfilePin.brs', 'source/UserProfileAvatar.brs', 'source/StrictJson.brs'] : []),
    ...(suite === 'UserProfilePinPolicy' ? ['source/UserProfilePinPolicy.brs', 'source/UserProfilePin.brs', 'source/UserProfileModel.brs', 'source/UserProfileStore.brs', 'source/UserProfileLifecycle.brs', 'source/UserProfileAvatar.brs', 'source/ConnectionStoreModel.brs'] : []),
    ...(suite === 'ProfilePinNavigation' ? ['source/UserProfilePin.brs', 'source/UserProfileScope.brs', 'components/ProfilePinNavigation.brs'] : []),
    ...(suite === 'DirectionsPinPad' ? ['components/DirectionsPinPad.brs'] : []),
    ...(suite === 'ProfileRosterNavigation' ? ['source/UserProfileScope.brs', 'components/ProfileRosterNavigation.brs'] : []),
    ...(suite === 'UserProfileRuntime' ? ['source/UserProfileRuntime.brs'] : []),
    ...(['UserProfileCredential', 'ConnectionNavigation', 'PlayerLifecycle'].includes(suite) ? ['source/UserProfileCredential.brs', 'source/UserProfileModel.brs', 'source/UserProfileStore.brs', 'source/UserProfileLifecycle.brs', 'source/UserProfilePin.brs', 'source/UserProfileAvatar.brs'] : []),
    ...(suite === 'UserProfileCredential' ? ['source/ConnectionStoreModel.brs'] : []),
    ...(suite === 'ProfileOwnSignInNavigation' ? ['source/DispatcharrSyncSettingsStore.brs', 'components/ProfileServerAdminNavigation.brs'] : []),
    ...(suite === 'UserProfileRemoval' ? ['source/UserProfileManagementPolicy.brs', 'source/UserProfilePinPolicy.brs', 'source/UserProfileScope.brs'] : []),
    ...(suite === 'UserProfileServerAdmin' ? ['source/UserProfileServerAdmin.brs', 'source/UserProfileModel.brs', 'source/UserProfileAvatar.brs', 'source/UserProfilePin.brs'] : []),
    ...(suite === 'ProfileServerAdminTask' ? ['components/ProfileServerAdminTask.brs', 'source/UserProfileServerAdmin.brs', 'source/UserProfileModel.brs', 'source/UserProfileAvatar.brs', 'source/UserProfilePin.brs'] : []),
    ...(suite === 'ProfileServerAdminNavigation' ? ['components/ProfileServerAdminNavigation.brs', 'source/UserProfileServerAdmin.brs', 'source/UserProfileScope.brs', 'source/UserProfileStore.brs', 'source/UserProfileLifecycle.brs', 'source/ConnectionStoreModel.brs', 'source/UserProfileModel.brs', 'source/UserProfileAvatar.brs', 'source/UserProfilePin.brs'] : []),
    ...(suite === 'PhoneSetupProfiles' ? ['components/PhoneSetupProfileNavigation.brs', 'source/PhoneSetupProfilePolicy.brs', 'source/PhoneSetupProfileImport.brs', 'source/UserProfileManagementPolicy.brs', 'source/UserProfilePinPolicy.brs', 'source/UserProfileAddressPolicy.brs', 'source/UserProfileStore.brs', 'source/UserProfileLifecycle.brs', 'source/ConnectionStoreModel.brs', 'source/UserProfileModel.brs', 'source/UserProfileAvatar.brs', 'source/UserProfilePin.brs'] : []),
    ...(suite === 'PhoneSetupProfileVerifyTask' ? ['components/PhoneSetupProfileVerifyTask.brs', 'source/PhoneSetupProfilePolicy.brs', 'source/PhoneSetupModel.brs', 'source/UserProfileModel.brs', 'source/UserProfileAvatar.brs', 'source/UserProfilePin.brs'] : []),
    ...(suite === 'PhoneSetupOnboarding' ? ['source/StrictJson.brs', 'source/PhoneSetupOnboardingStore.brs', 'source/DispatcharrSyncSettingsStore.brs', 'source/UserProfileStore.brs', 'source/UserProfileModel.brs', 'source/UserProfileAvatar.brs', 'source/UserProfilePin.brs', 'source/ConnectionStoreModel.brs'] : []),
    ...(suite === 'DispatcharrSyncMapping' ? ['source/DispatcharrSyncKey.brs', 'source/DispatcharrSyncMapping.brs'] : []),
    ...(suite === 'ProfileSwitcherNavigation' ? ['components/ProfileSwitcherNavigation.brs', 'components/ProfileBaselineNavigation.brs', 'source/UserProfilePicker.brs', 'source/UserProfileScope.brs', 'source/UserProfileModel.brs', 'source/UserProfileStore.brs', 'source/UserProfileLifecycle.brs', 'source/UserProfileAvatar.brs', 'source/UserProfilePin.brs', 'source/ConnectionStoreModel.brs'] : []),
    ...(suite === 'DispatcharrSyncAckStore' ? ['source/DispatcharrSyncSettingsStore.brs'] : []),
    ...(['ProfilePickerNavigation', 'UserProfileManagementPolicy', 'ProfileAdultPinNavigation', 'ProfileManagementNavigation', 'UserProfileSwitch', 'UserProfileOwnSignIn', 'UserProfileChildOwnSignIn'].includes(suite) ? ['source/UserProfileManagementPolicy.brs', 'source/UserProfilePinPolicy.brs', 'source/UserProfileModel.brs', 'source/UserProfileStore.brs', 'source/UserProfileLifecycle.brs', 'source/UserProfilePin.brs', 'source/UserProfileAvatar.brs', 'source/ConnectionStoreModel.brs'] : []),
    ...(['UserProfileOwnSignIn', 'UserProfileChildOwnSignIn'].includes(suite) ? ['source/UserProfileOwnSignIn.brs', 'source/UserProfileAddressPolicy.brs', 'source/StrictJson.brs'] : []),
    ...(suite === 'UserProfileOwnSignIn' ? ['source/UserProfileAdd.brs', 'source/UserProfileScope.brs', 'source/DispatcharrSyncKey.brs', 'source/DispatcharrSyncRoster.brs', 'source/DispatcharrSyncMerge.brs', 'source/DispatcharrSyncSettingsStore.brs'] : []),
    ...(suite === 'UserProfileAddressPolicy' ? ['source/UserProfileAddressPolicy.brs', 'source/UserProfileModel.brs', 'source/UserProfileStore.brs', 'source/UserProfileLifecycle.brs', 'source/UserProfilePin.brs', 'source/UserProfileAvatar.brs', 'source/ConnectionStoreModel.brs'] : []),
    ...(suite === 'UserProfileAddressStore' ? ['source/UserProfileAddressStore.brs', 'source/UserProfileAddressPolicy.brs', 'source/UserProfileScope.brs', 'source/UserProfileModel.brs', 'source/UserProfileStore.brs', 'source/UserProfileLifecycle.brs', 'source/UserProfilePin.brs', 'source/UserProfileAvatar.brs', 'source/ConnectionStoreModel.brs'] : []),
    ...(suite === 'UserProfileDefaultReplacement' ? ['source/UserProfileModel.brs', 'source/UserProfileStore.brs', 'source/UserProfileLifecycle.brs', 'source/UserProfilePin.brs', 'source/UserProfileAvatar.brs', 'source/ConnectionStoreModel.brs'] : []),
    ...(suite === 'UserProfileLiveDefault' ? ['source/UserProfileModel.brs', 'source/UserProfileStore.brs', 'source/UserProfileLifecycle.brs', 'source/UserProfilePin.brs', 'source/UserProfileAvatar.brs', 'source/ConnectionStoreModel.brs', 'source/UserProfileAddressPolicy.brs', 'source/UserProfileOwnSignIn.brs'] : []),
    ...(suite === 'UserProfileNavigation' ? ['source/UserProfileScope.brs', 'source/UserProfileRetirement.brs'] : []),
    ...(suite === 'ProfileOwnSignInNavigation' ? ['components/ProfileOwnSignInNavigation.brs', 'components/SettingsNavigation.brs', 'source/UserProfileModel.brs', 'source/UserProfileStore.brs', 'source/UserProfileLifecycle.brs', 'source/UserProfilePin.brs', 'source/UserProfileAvatar.brs', 'source/UserProfileScope.brs', 'source/UserProfileSwitch.brs', 'source/UserProfileOwnSignIn.brs', 'source/UserProfileAddressPolicy.brs', 'source/StrictJson.brs', 'source/ConnectionStoreModel.brs'] : []),
    ...(suite === 'ProfileChildUnavailableNavigation' ? ['components/ProfileChildUnavailableNavigation.brs', 'source/UserProfileAddressPolicy.brs', 'source/UserProfileModel.brs', 'source/UserProfileStore.brs', 'source/UserProfileLifecycle.brs', 'source/UserProfilePin.brs', 'source/UserProfileAvatar.brs', 'source/UserProfileCredential.brs', 'source/UserProfileChildAccess.brs', 'source/ConnectionStoreModel.brs'] : []),
    ...(suite === 'ProfileChildRejectedNavigation' ? ['components/ProfileChildRejectedNavigation.brs', 'source/UserProfileModel.brs', 'source/UserProfileStore.brs', 'source/UserProfileChildAccess.brs', 'source/ConnectionStoreModel.brs'] : []),
    ...(suite === 'UserProfileSwitch' ? ['source/UserProfileSwitch.brs', 'source/UserProfileAddressPolicy.brs', 'source/UserProfileScope.brs', 'source/StrictJson.brs', 'source/UserProfileCredential.brs'] : []),
    ...(['UserProfileChildAccess', 'UserProfileChildRejectedPrompt'].includes(suite) ? ['source/UserProfileChildAccess.brs', 'source/UserProfileStore.brs', 'source/UserProfileModel.brs', 'source/ConnectionStoreModel.brs'] : []),
    ...(suite === 'UserProfileChildActivation' ? ['source/UserProfileModel.brs', 'source/UserProfileStore.brs', 'source/UserProfileLifecycle.brs', 'source/UserProfilePin.brs', 'source/UserProfileAvatar.brs', 'source/ConnectionStoreModel.brs'] : []),
    ...(suite === 'ProfileSwitchNavigation' ? ['components/ProfileSwitchNavigation.brs', 'components/DvrSettlementNavigation.brs', 'source/UserProfileCredential.brs', 'source/UserProfileManagementPolicy.brs', 'source/UserProfilePinPolicy.brs', 'source/UserProfileScope.brs', 'source/UserProfileModel.brs', 'source/UserProfileStore.brs', 'source/UserProfileLifecycle.brs', 'source/UserProfilePin.brs', 'source/UserProfileAvatar.brs', 'source/ConnectionStoreModel.brs'] : []),
    ...(suite === 'ProfileSwitchRollbackProtection' ? ['components/ProfileSwitchNavigation.brs', 'source/UserProfileScope.brs', 'source/UserProfileModel.brs', 'source/UserProfileStore.brs', 'source/UserProfileLifecycle.brs', 'source/UserProfilePin.brs', 'source/UserProfileAvatar.brs', 'source/ConnectionStoreModel.brs'] : []),
    ...(['DispatcharrSyncSwitchRoster', 'DispatcharrSyncSwitchRosterStore', 'DispatcharrSyncUnavailableChildRoster'].includes(suite) ? ['source/DispatcharrSyncSwitchRoster.brs', 'source/DispatcharrSyncKey.brs', 'source/DispatcharrSyncRoster.brs', 'source/DispatcharrSyncMerge.brs', 'source/UserProfileScope.brs', 'source/UserProfileModel.brs', 'source/UserProfileStore.brs', 'source/UserProfileLifecycle.brs', 'source/UserProfilePin.brs', 'source/UserProfileAvatar.brs', 'source/ConnectionStoreModel.brs'] : []),
    ...(suite === 'DispatcharrSyncUnavailableChildRoster' ? ['source/UserProfileManagementPolicy.brs', 'source/UserProfilePinPolicy.brs'] : []),
    ...(suite === 'DispatcharrSyncSwitchRosterStore' ? ['source/DispatcharrSyncSwitchRosterStore.brs', 'source/DispatcharrSyncSettingsStore.brs', 'source/UserProfileRetirement.brs', 'source/UserProfileCredential.brs', 'source/UserProfileManagementPolicy.brs', 'source/UserProfilePinPolicy.brs', 'source/StrictJson.brs'] : []),
    ...(['ProfileSwitchNavigation', 'ProfileSwitchRollbackProtection', 'ProfileSwitchRecordingSettlement', 'PlayerLifecycle', 'ConnectionNavigation', 'ProfileSwitchRosterNavigation', 'ProfileSwitchRosterAdoption'].includes(suite) ? ['components/ProfileSwitchRosterNavigation.brs', 'components/ProfileDefaultRetirementNavigation.brs', 'components/ProfileSyncNavigation.brs', 'components/ProfileSyncSessionNavigation.brs', 'components/ProfileSyncSettingsNavigation.brs', 'source/DispatcharrSyncSettingsStore.brs'] : []),
    ...(['ProfileSwitchRosterNavigation', 'ProfileSwitchRosterAdoption'].includes(suite) ? ['components/ProfileSwitchNavigation.brs', 'components/ProfilePinNavigation.brs', 'components/DvrSettlementNavigation.brs', 'source/DispatcharrSyncSwitchRoster.brs', 'source/DispatcharrSyncSwitchRosterStore.brs', 'source/UserProfileRetirement.brs', 'source/DispatcharrSyncKey.brs', 'source/DispatcharrSyncRoster.brs', 'source/DispatcharrSyncMerge.brs', 'source/UserProfileScope.brs', 'source/UserProfileModel.brs', 'source/UserProfileStore.brs', 'source/UserProfileLifecycle.brs', 'source/UserProfilePin.brs', 'source/UserProfileAvatar.brs', 'source/UserProfileCredential.brs', 'source/ConnectionStoreModel.brs'] : []),
    ...(suite === 'ProfileSwitchRosterAdoption' ? ['source/UserProfileSwitch.brs', 'source/UserProfileAddressPolicy.brs', 'source/StrictJson.brs', 'source/UserProfileManagementPolicy.brs', 'source/UserProfilePinPolicy.brs'] : []),
    ...(suite === 'ProfileSwitchRosterNavigation' ? ['source/UserProfileManagementPolicy.brs', 'source/UserProfilePinPolicy.brs', 'source/StrictJson.brs'] : []),
    ...(suite === 'ProfileSwitchRecordingSettlement' ? ['components/ProfileSwitchNavigation.brs', 'components/DvrSettlementNavigation.brs', 'components/DvrNavigation.brs', 'source/UserProfileScope.brs', 'source/UserProfileModel.brs', 'source/UserProfileStore.brs', 'source/UserProfileLifecycle.brs', 'source/UserProfilePin.brs', 'source/UserProfileAvatar.brs', 'source/UserProfileManagementPolicy.brs', 'source/UserProfilePinPolicy.brs', 'source/ConnectionStoreModel.brs'] : []),
    ...(suite === 'SettingsChildModel' ? ['source/SettingsModel.brs'] : []),
    ...(suite === 'SettingsChildNavigation' ? ['source/SettingsModel.brs', 'components/SettingsNavigation.brs'] : []),
    ...(['ProfileAdultPinNavigation', 'ProfileManagementNavigation'].includes(suite) ? ['components/ProfileAdultPinNavigation.brs'] : []),
    ...(suite === 'ProfileManagementNavigation' ? ['components/ProfileManagementNavigation.brs', 'source/UserProfileScope.brs'] : []),
    ...(suite === 'HttpTransport' ? ['source/HttpTransport.brs'] : []),
    ...(suite === 'StrictJson' ? ['source/StrictJson.brs'] : []),
    ...(['PreferenceModel', 'LineupHistoryReconciliation', 'PlayerLifecycle', 'ConnectionNavigation', 'UserProfileNavigation', 'ProfileSetupFence', 'PhoneSetupNavigation', 'PhoneSetupAutoAdd', 'ArchiveController'].includes(suite) ? ['source/StrictJson.brs'] : []),
    ...(suite === 'UserProfilePin' ? ['source/UserProfilePin.brs'] : []),
    ...(['UserProfileModel', 'UserProfileStore', 'UserProfileLifecycle', 'UserProfileForget', 'UserProfileNavigation', 'UserProfileRemoval'].includes(suite) ? ['source/UserProfileModel.brs'] : []),
    ...(suite === 'UserProfileAvatar' ? ['source/UserProfileAvatar.brs'] : []),
    ...(['UserProfileStore', 'UserProfileLifecycle', 'UserProfileForget', 'UserProfileNavigation', 'UserProfileRemoval'].includes(suite) ? ['source/UserProfileStore.brs', 'source/UserProfileLifecycle.brs', 'source/UserProfilePin.brs', 'source/UserProfileAvatar.brs', 'source/ConnectionStoreModel.brs'] : []),
    ...(['UserProfileForget', 'UserProfileRemoval'].includes(suite) ? ['source/UserProfileCleanup.brs', 'source/StrictJson.brs'] : []),
    ...(['UserProfileNavigation', 'ProfileSetupFence', 'ConnectionNavigation', 'PlayerLifecycle', 'PhoneSetupNavigation', 'PhoneSetupAutoAdd'].includes(suite) ? ['components/UserProfileNavigation.brs', 'source/UserProfileAddressPolicy.brs'] : []),
    ...(['ProfileSetupFence', 'PhoneSetupNavigation', 'PhoneSetupAutoAdd'].includes(suite) ? ['source/UserProfileModel.brs', 'source/UserProfileStore.brs', 'source/UserProfileLifecycle.brs', 'source/UserProfilePin.brs', 'source/UserProfileAvatar.brs'] : []),
    ...(suite === 'PhoneSetupNavigation' ? ['source/UserProfileScope.brs', 'source/UserProfileCredential.brs'] : []),
    ...(suite === 'ProfileSetupFence' ? ['components/ConnectionNavigation.brs', 'components/PhoneSetupNavigation.brs', 'source/ConnectionStoreModel.brs'] : []),
    ...(suite === 'DvrRecordingModel' ? ['source/DvrRecordingModel.brs'] : []),
    ...(suite === 'DvrRecordingModel' ? ['source/DvrSeriesModel.brs'] : []),
    ...(['DvrPresentationModel', 'DvrNavigation', 'DvrHandoff', 'DvrView'].includes(suite) ? ['source/DvrPresentationModel.brs'] : []),
    'source/MediaSessionModel.brs', 'source/VodModel.brs', 'source/VodState.brs', 'source/VodPlaybackSupport.brs',
    ...(['VodSeriesTarget', 'VodSeriesTask', 'VodShelfTask'].includes(suite) ? ['source/VodSeriesTarget.brs'] : []), 'source/CatchupModel.brs',
    ...(['RecordingSeekModel', 'OnDemandPlayer'].includes(suite) ? ['source/RecordingSeekModel.brs'] : []),
    'source/DiagnosticModel.brs',
    'source/NavigationModel.brs', 'source/DescriptionModel.brs',
    ...(['SettingsModel', 'SettingsRail', 'SettingsHubInput'].includes(suite) ? ['source/SettingsModel.brs'] : []),
    ...(['SettingsRail', 'SettingsHubInput'].includes(suite) ? ['components/SettingsRail.brs'] : []),
    ...(suite === 'SettingsHubInput' ? ['components/SettingsHub.brs'] : []),
    ...(suite === 'SettingsModel' ? ['components/SettingsNavigation.brs'] : []),
    ...(['TmdbModel', 'TmdbTask', 'VodDescriptionInput'].includes(suite) ? ['source/TmdbModel.brs'] : []),
    ...(suite === 'TmdbTask' ? ['components/TmdbTask.brs'] : []),
    ...(suite === 'VodShelfTask' ? ['components/VodShelfTask.brs'] : []),
    ...(['PlayerLifecycle', 'ConnectionNavigation', 'MemoryCleanup'].includes(suite) ? ['components/AerioScene.brs'] : []),
    ...(['PlayerLifecycle', 'ConnectionNavigation'].includes(suite) ? ['components/SettingsNavigation.brs'] : []),
    ...(['PlayerLifecycle', 'ConnectionNavigation'].includes(suite) ? ['components/ProfileRosterNavigation.brs'] : []),
    ...(['PlayerLifecycle', 'ConnectionNavigation'].includes(suite) ? ['components/ProfileAdultPinNavigation.brs', 'components/ProfileManagementNavigation.brs'] : []),
    ...(['PlayerLifecycle', 'ConnectionNavigation'].includes(suite) ? ['components/ProfileSwitchNavigation.brs'] : []),
    ...(['PlayerLifecycle', 'ConnectionNavigation'].includes(suite) ? ['components/ProfileChildUnavailableNavigation.brs'] : []),
    ...(['PlayerLifecycle', 'ConnectionNavigation'].includes(suite) ? ['components/ProfileChildRejectedNavigation.brs'] : []),
    ...(['PlayerLifecycle', 'ConnectionNavigation'].includes(suite) ? ['source/UserProfileChildAccess.brs'] : []),
    ...(['PlayerLifecycle', 'ConnectionNavigation'].includes(suite) ? ['components/ProfileOwnSignInNavigation.brs'] : []),
    ...(['PlayerLifecycle', 'ConnectionNavigation'].includes(suite) ? ['components/PhoneSetupNavigation.brs'] : []),
    ...(suite === 'PlayerLifecycle' ? ['components/PhoneSetupOnboardingNavigation.brs', 'source/PhoneSetupOnboardingStore.brs', 'source/PhoneSetupProfilePolicy.brs', 'source/UserProfileScope.brs'] : []),
    ...(suite === 'ConnectionNavigation' ? ['components/ConnectionNavigation.brs'] : []),
    ...(suite === 'ConnectionAuthTask' ? ['components/DispatcharrTask.brs'] : []),
    ...(suite === 'XtreamTask' ? ['components/XtreamTask.brs'] : []),
    ...(suite === 'XtreamVodTask' ? ['components/XtreamVodTask.brs'] : []),
    ...(suite === 'StreamSourceTask' ? ['components/StreamSourceTask.brs'] : []),
    ...(suite === 'GuideMenu' ? ['components/GuideSettings.brs'] : []),
    ...(suite === 'GuideUnifiedSearch' ? ['components/GuideView.brs', 'components/GuideUnifiedSearch.brs'] : []),
    ...(suite === 'ProgramSearchView' ? ['components/ProgramSearchView.brs'] : []),
    ...(suite === 'LogoCache' ? ['components/LogoCacheTask.brs', 'components/GuideLogos.brs'] : []),
    ...(suite === 'VideoInput' ? ['components/AerioVideo.brs'] : []),
    ...(suite === 'GuideInput' ? ['components/GuideView.brs'] : []),
    ...(['GuideInput', 'GuideRemoteInput'].includes(suite) ? ['components/GuideRemoteInput.brs'] : []),
    ...(['PlayerLifecycle', 'PlayerRemoteInput'].includes(suite) ? ['components/PlayerRemoteInput.brs'] : []),
    ...(suite === 'GroupInput' ? ['components/GroupNavigator.brs'] : []),
    ...(['PlayerOkHold', 'PlayerLifecycle'].includes(suite) ? ['components/PlayerOptionsShortcut.brs'] : []),
    ...(['StartupRecovery', 'PlayerLifecycle'].includes(suite) ? ['components/StartupRecovery.brs'] : []),
    ...(suite === 'PlayerLifecycle' ? ['components/HlsSessionLifecycle.brs', 'components/LiveRecovery.brs', 'components/PlaybackFailure.brs', 'components/RadioPresentation.brs'] : []),
    ...(suite === 'RadioPresentation' ? ['components/AerioScene.brs', 'components/RadioPresentation.brs', 'components/PlayerRemoteInput.brs', 'components/AacStartup.brs', 'components/PlayerOptionsShortcut.brs', 'components/StartupRecovery.brs', 'components/HlsSessionLifecycle.brs', 'components/LiveRecovery.brs', 'components/PlaybackFailure.brs', 'components/MediaNavigation.brs', 'components/DvrNavigation.brs', 'components/ProfileRefreshNavigation.brs', 'components/ConnectionNavigation.brs', 'source/ConnectionStoreModel.brs', 'source/SettingsModel.brs'] : []),
    ...(['RadioPresentation', 'PlayerLifecycle', 'PlaybackFailure'].includes(suite) ? ['source/RadioModel.brs'] : []),
    ...(['PlayerLifecycle', 'DvrHandoff'].includes(suite) ? ['components/MediaNavigation.brs', 'components/DvrPlayback.brs'] : []),
    ...(suite === 'DvrNavigation' ? ['components/MediaNavigation.brs', 'components/DvrNavigation.brs', 'components/DvrSeriesNavigation.brs', 'components/DvrPlayback.brs'] : []),
    ...(suite === 'DvrView' ? ['components/DvrView.brs'] : []),
    ...(suite === 'PlayerLifecycle' ? ['components/Diagnostics.brs'] : []),
    ...(suite === 'CatchupTask' ? ['components/CatchupTask.brs'] : []),
    ...(suite === 'OnDemandPlayer' ? ['components/OnDemandPlayer.brs'] : []),
    ...(suite === 'PlayerInfoClock' ? ['components/PlayerInfo.brs'] : []),
    ...(['ArchiveController', 'XtreamGuideOverride'].includes(suite) ? ['components/MediaNavigation.brs'] : []),
    ...(['VodSeriesLoader', 'VodSeriesTask', 'VodShelfTask'].includes(suite) ? ['source/VodSeriesLoader.brs'] : []),
    ...(suite === 'VodSeriesTask' ? ['components/VodTask.brs'] : []),
    ...(suite === 'VodDescriptionInput' ? ['components/VodView.brs', 'components/VodMetadata.brs'] : []),
    ...(suite === 'LiveRecovery' ? ['components/LiveRecovery.brs'] : []),
    ...(suite === 'PlaybackFailure' ? ['components/PlaybackFailure.brs'] : []),
    ...(['AacStartup', 'PlayerLifecycle', 'VodDeepLinkNavigation'].includes(suite) ? ['components/AacStartup.brs'] : []),
    ...(suite === 'CapabilityTask' ? ['components/CapabilityTask.brs'] : []),
    ...(suite === 'PlayerOptionsInput' ? ['components/PlayerOptions.brs'] : []),
    ...(suite === 'PlayerControls' ? ['components/PlayerControls.brs'] : []),
    ...(suite === 'HttpPolicy' ? ['source/DispatcharrHttp.brs'] : []),
    ...(suite === 'GuideTaskCache' ? ['components/GuideTask.brs', 'components/XmltvGuideTask.brs'] : []),
    ...(['GuideMappingFallback', 'MemoryCleanup'].includes(suite) ? ['components/GuideCache.brs'] : []),
    ...(suite === 'XtreamGuideOverride' ? ['components/ConnectionNavigation.brs', 'components/GuideCache.brs', 'source/ConnectionStoreModel.brs', 'source/XtreamModel.brs', 'source/XtreamArchiveModel.brs'] : []),
    ...(suite === 'MappingTask' ? ['components/MappingTask.brs'] : []),
    ...(suite === 'MappingDetailModel' ? ['components/MappingDetailFetch.brs'] : []),
    ...(suite === 'MediaServerModel' ? ['source/ProfilePlex.brs', 'source/MediaServerStore.brs', 'source/MediaServerModel.brs', 'source/MediaServerKeys.brs', 'source/MediaServerLists.brs', 'source/MediaServerLibrary.brs', 'source/MediaServerLetters.brs', 'source/MediaServerWatch.brs', 'source/MediaServerTitle.brs', 'source/MediaServerSetup.brs', 'source/MediaServerRules.brs', 'source/MediaServerArt.brs', 'source/MediaServerProbe.brs'] : []),
    `tests/${suite}.test.brs`,
    ...(suite === 'PlayerLifecycle' ? [`tests/entries/${name}.brs`] : []),
  ];
  // Screens that switch profiles call into the media server file, which most suites do not load.
  if (args.some((file) => /(AerioScene|ConnectionNavigation|ProfileSwitchNavigation)\.brs$/.test(file) && file.startsWith('components/'))
      && !args.includes('components/MediaServerNavigation.brs')) args.push('tests/support/AdoptProfileSignIn.brs');
  // Playback reports playlist progress to Plex through the media server file.
  if (args.includes('components/MediaNavigation.brs') && !args.includes('components/MediaServerNavigation.brs')) args.push('tests/support/PlaylistPlexProgress.brs');
  if (args.includes('components/PhoneSetupOnboardingNavigation.brs') && !args.includes('components/MediaServerSetupNavigation.brs')) args.push('tests/support/OfferMediaServerSetup.brs');
  const result = spawnSync(process.execPath, args, { encoding: 'utf8' });
  process.stdout.write(result.stdout ?? '');
  process.stderr.write(result.stderr ?? '');
  if (result.error) throw result.error;
  if (result.status !== 0 || !result.stdout.includes('ALL TESTS PASSED')) {
    process.stderr.write(`Failed suite: ${name}\n`);
    process.exit(1);
  }
}
if (requested.length) process.exit(0);

const profileSuite = spawnSync(process.execPath, [
  'node_modules/brs/bin/cli.js', '--root', 'tests/unit-root',
  'source/DispatcharrModel.brs', 'source/ChannelProfileModel.brs',
  'tests/ChannelProfileModel.test.brs',
], { encoding: 'utf8' });
process.stdout.write(profileSuite.stdout ?? '');
process.stderr.write(profileSuite.stderr ?? '');
if (profileSuite.error) throw profileSuite.error;
if (profileSuite.status !== 0 || !profileSuite.stdout.includes('ALL TESTS PASSED')) {
  process.stderr.write('Failed suite: ChannelProfileModel\n');
  process.exit(1);
}

const profileTaskSuite = spawnSync(process.execPath, [
  'node_modules/brs/bin/cli.js', '--root', 'tests/unit-root',
  'source/DispatcharrModel.brs', 'source/ChannelProfileModel.brs', 'source/HttpPolicy.brs',
  'components/ProfileTask.brs', 'tests/ProfileTask.test.brs',
], { encoding: 'utf8' });
process.stdout.write(profileTaskSuite.stdout ?? '');
process.stderr.write(profileTaskSuite.stderr ?? '');
if (profileTaskSuite.error) throw profileTaskSuite.error;
if (profileTaskSuite.status !== 0 || !profileTaskSuite.stdout.includes('ALL TESTS PASSED')) {
  process.stderr.write('Failed suite: ProfileTask\n');
  process.exit(1);
}

// Synthetic crypto arithmetic and fake installer/console regression tests only.
// These commands never connect to a Roku or install a development package.
for (const args of [
  ['scripts/test-setup-qr.mjs'],
  ['--test', 'scripts/setup-receiver-isolation.test.mjs', 'scripts/channel-logo-isolation.test.mjs', 'scripts/ui-audit-isolation.test.mjs'],
  ['scripts/test-setup-x25519.mjs'],
  ['--test', 'scripts/validate-phone-setup-native.test.mjs'],
]) {
  const result = spawnSync(process.execPath, args, { encoding: 'utf8', timeout: 600000 });
  process.stdout.write(result.stdout ?? '');
  process.stderr.write(result.stderr ?? '');
  if (result.error) throw result.error;
  if (result.status !== 0) process.exit(1);
}

const pairingBuild = spawnSync('python3', ['-m', 'unittest', 'scripts/pairing_test_build_test.py', 'scripts/phone_normal_probe_test.py', 'scripts/reliability_probe_test.py', 'scripts/ui_library_audit_test.py', 'scripts/ui_assets_test.py', 'scripts/profile_probe_test.py'], { encoding: 'utf8' });
process.stdout.write(pairingBuild.stdout ?? '');
process.stderr.write(pairingBuild.stderr ?? '');
if (pairingBuild.error) throw pairingBuild.error;
if (pairingBuild.status !== 0) process.exit(1);
