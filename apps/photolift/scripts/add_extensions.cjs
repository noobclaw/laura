// Adds PixelLift's Photos editing extension (PixelLiftEdit) and share
// extension (PixelLiftShare) to ios/Runner.xcodeproj/project.pbxproj, plus
// the shared Core ML engine source (Runner/PhotoLiftCoreML.mm), the App Group
// entitlement and the privacy manifest. Idempotent.
//
// No Xcode on the authoring machine, so the project is edited as text with
// fixed object ids (same approach as scripts/add_widget_target.cjs).
const fs = require('fs');
const path = require('path');

const proj = path.join(__dirname, '..', 'ios', 'Runner.xcodeproj', 'project.pbxproj');
let s = fs.readFileSync(proj, 'utf8');
if (s.includes('PixelLiftEdit.appex')) {
  console.log('already present');
  process.exit(0);
}

const id = (n) => 'PX' + '0'.repeat(20) + n.toString(16).toUpperCase().padStart(2, '0');
let n = 0;
const next = () => id(++n);

const RUNNER_TARGET = '97C146ED1CF9000F007C117D';
const RUNNER_SOURCES = '97C146EA1CF9000F007C117D';
const RUNNER_RESOURCES = '97C146EC1CF9000F007C117D';
const GENERATED_XCCONFIG = '9740EEB31CF90195004384FC';
const PROJECT = '97C146E61CF9000F007C117D';
const MODELS = ['general-x4v3-dn0', 'general-x4v3-dn05', 'general-x4v3-dn1'];

function insertBefore(marker, text) {
  if (!s.includes(marker)) throw new Error('marker missing: ' + marker);
  s = s.replace(marker, text + marker);
}
function replaceOnce(from, to) {
  if (!s.includes(from)) throw new Error('anchor missing: ' + from);
  s = s.replace(from, to);
}
function addToList(objectHeader, listName, line) {
  const i = s.indexOf(objectHeader);
  if (i < 0) throw new Error('object missing: ' + objectHeader);
  const j = s.indexOf(`${listName} = (`, i);
  const k = j + `${listName} = (`.length;
  s = s.slice(0, k) + `\n\t\t\t\t${line},` + s.slice(k);
}

// ---- file references -------------------------------------------------------
const F = {
  coremlH: next(), coremlMM: next(), tiling: next(), runnerEnt: next(), runnerPriv: next(),
  sharedSwift: next(), bridge: next(),
  editSwift: next(), editPlist: next(), editEnt: next(), editPriv: next(),
  shareSwift: next(), sharePlist: next(), shareEnt: next(), sharePriv: next(),
  editAppex: next(), shareAppex: next(),
  models: MODELS.map(() => next()),
};
const G = { shared: next(), edit: next(), share: next(), models: next() };
const T = { edit: next(), share: next() };
const P = {
  embed: next(),
  editSources: next(), editFrameworks: next(), editResources: next(),
  shareSources: next(), shareFrameworks: next(), shareResources: next(),
};
const B = {
  coremlRunner: next(), coremlEdit: next(), coremlShare: next(),
  runnerPriv: next(),
  sharedEdit: next(), sharedShare: next(),
  editSwift: next(), editPriv: next(),
  shareSwift: next(), sharePriv: next(),
  embedEdit: next(), embedShare: next(),
  modelsEdit: MODELS.map(() => next()),
  modelsShare: MODELS.map(() => next()),
};
const X = { proxyEdit: next(), proxyShare: next(), depEdit: next(), depShare: next() };
const C = {
  edit: [next(), next(), next()], editList: next(),
  share: [next(), next(), next()], shareList: next(),
};

const ref = (idv, name, p, type, extra = '') =>
  `\t\t${idv} /* ${name} */ = {isa = PBXFileReference; ${extra}lastKnownFileType = ${type}; ${p === name ? '' : `name = ${name}; `}path = ${p}; sourceTree = "<group>"; };\n`;

insertBefore('/* End PBXFileReference section */',
  ref(F.coremlH, 'PhotoLiftCoreML.h', 'PhotoLiftCoreML.h', 'sourcecode.c.h') +
  ref(F.coremlMM, 'PhotoLiftCoreML.mm', 'PhotoLiftCoreML.mm', 'sourcecode.cpp.objcpp') +
  ref(F.tiling, 'photolift_tiling.h', '../native/photolift_tiling.h', 'sourcecode.c.h') +
  ref(F.runnerEnt, 'Runner.entitlements', 'Runner.entitlements', 'text.plist.entitlements') +
  ref(F.runnerPriv, 'PrivacyInfo.xcprivacy', 'PrivacyInfo.xcprivacy', 'text.xml') +
  ref(F.sharedSwift, 'ExtensionRestore.swift', 'ExtensionRestore.swift', 'sourcecode.swift') +
  ref(F.bridge, 'ExtensionBridging.h', 'ExtensionBridging.h', 'sourcecode.c.h') +
  ref(F.editSwift, 'PhotoEditingViewController.swift', 'PhotoEditingViewController.swift', 'sourcecode.swift') +
  ref(F.editPlist, 'Info.plist', 'Info.plist', 'text.plist.xml') +
  ref(F.editEnt, 'PixelLiftEdit.entitlements', 'PixelLiftEdit.entitlements', 'text.plist.entitlements') +
  ref(F.editPriv, 'PrivacyInfo.xcprivacy', 'PrivacyInfo.xcprivacy', 'text.xml') +
  ref(F.shareSwift, 'ShareViewController.swift', 'ShareViewController.swift', 'sourcecode.swift') +
  ref(F.sharePlist, 'Info.plist', 'Info.plist', 'text.plist.xml') +
  ref(F.shareEnt, 'PixelLiftShare.entitlements', 'PixelLiftShare.entitlements', 'text.plist.entitlements') +
  ref(F.sharePriv, 'PrivacyInfo.xcprivacy', 'PrivacyInfo.xcprivacy', 'text.xml') +
  MODELS.map((m, i) => ref(F.models[i], `${m}.mlpackage`, `../assets/models/coreml/${m}.mlpackage`, 'folder.mlpackage')).join('') +
  `\t\t${F.editAppex} /* PixelLiftEdit.appex */ = {isa = PBXFileReference; explicitFileType = "wrapper.app-extension"; includeInIndex = 0; path = PixelLiftEdit.appex; sourceTree = BUILT_PRODUCTS_DIR; };\n` +
  `\t\t${F.shareAppex} /* PixelLiftShare.appex */ = {isa = PBXFileReference; explicitFileType = "wrapper.app-extension"; includeInIndex = 0; path = PixelLiftShare.appex; sourceTree = BUILT_PRODUCTS_DIR; };\n`);

// ---- build files -----------------------------------------------------------
const bf = (idv, name, phase, fileRef, extra = '') =>
  `\t\t${idv} /* ${name} in ${phase} */ = {isa = PBXBuildFile; fileRef = ${fileRef} /* ${name} */; ${extra}};\n`;
insertBefore('/* End PBXBuildFile section */',
  bf(B.coremlRunner, 'PhotoLiftCoreML.mm', 'Sources', F.coremlMM) +
  bf(B.coremlEdit, 'PhotoLiftCoreML.mm', 'Sources', F.coremlMM) +
  bf(B.coremlShare, 'PhotoLiftCoreML.mm', 'Sources', F.coremlMM) +
  bf(B.runnerPriv, 'PrivacyInfo.xcprivacy', 'Resources', F.runnerPriv) +
  bf(B.sharedEdit, 'ExtensionRestore.swift', 'Sources', F.sharedSwift) +
  bf(B.sharedShare, 'ExtensionRestore.swift', 'Sources', F.sharedSwift) +
  bf(B.editSwift, 'PhotoEditingViewController.swift', 'Sources', F.editSwift) +
  bf(B.editPriv, 'PrivacyInfo.xcprivacy', 'Resources', F.editPriv) +
  bf(B.shareSwift, 'ShareViewController.swift', 'Sources', F.shareSwift) +
  bf(B.sharePriv, 'PrivacyInfo.xcprivacy', 'Resources', F.sharePriv) +
  bf(B.embedEdit, 'PixelLiftEdit.appex', 'Embed Foundation Extensions', F.editAppex, 'settings = {ATTRIBUTES = (RemoveHeadersOnCopy, ); }; ') +
  bf(B.embedShare, 'PixelLiftShare.appex', 'Embed Foundation Extensions', F.shareAppex, 'settings = {ATTRIBUTES = (RemoveHeadersOnCopy, ); }; ') +
  MODELS.map((m, i) => bf(B.modelsEdit[i], `${m}.mlpackage`, 'Sources', F.models[i])).join('') +
  MODELS.map((m, i) => bf(B.modelsShare[i], `${m}.mlpackage`, 'Sources', F.models[i])).join(''));

// ---- proxies / dependencies ------------------------------------------------
const proxy = (idv, target, name) => `\t\t${idv} /* PBXContainerItemProxy */ = {
\t\t\tisa = PBXContainerItemProxy;
\t\t\tcontainerPortal = ${PROJECT} /* Project object */;
\t\t\tproxyType = 1;
\t\t\tremoteGlobalIDString = ${target};
\t\t\tremoteInfo = ${name};
\t\t};
`;
insertBefore('/* End PBXContainerItemProxy section */', proxy(X.proxyEdit, T.edit, 'PixelLiftEdit') + proxy(X.proxyShare, T.share, 'PixelLiftShare'));
const dep = (idv, target, name, proxyId) => `\t\t${idv} /* PBXTargetDependency */ = {
\t\t\tisa = PBXTargetDependency;
\t\t\ttarget = ${target} /* ${name} */;
\t\t\ttargetProxy = ${proxyId} /* PBXContainerItemProxy */;
\t\t};
`;
insertBefore('/* End PBXTargetDependency section */', dep(X.depEdit, T.edit, 'PixelLiftEdit', X.proxyEdit) + dep(X.depShare, T.share, 'PixelLiftShare', X.proxyShare));

// ---- build phases ----------------------------------------------------------
insertBefore('/* End PBXCopyFilesBuildPhase section */',
`\t\t${P.embed} /* Embed Foundation Extensions */ = {
\t\t\tisa = PBXCopyFilesBuildPhase;
\t\t\tbuildActionMask = 2147483647;
\t\t\tdstPath = "";
\t\t\tdstSubfolderSpec = 13;
\t\t\tfiles = (
\t\t\t\t${B.embedEdit} /* PixelLiftEdit.appex in Embed Foundation Extensions */,
\t\t\t\t${B.embedShare} /* PixelLiftShare.appex in Embed Foundation Extensions */,
\t\t\t);
\t\t\tname = "Embed Foundation Extensions";
\t\t\trunOnlyForDeploymentPostprocessing = 0;
\t\t};
`);
const phase = (idv, isa, name, files) => `\t\t${idv} /* ${name} */ = {
\t\t\tisa = ${isa};
\t\t\tbuildActionMask = 2147483647;
\t\t\tfiles = (
${files.map((f) => `\t\t\t\t${f},\n`).join('')}\t\t\t);
\t\t\trunOnlyForDeploymentPostprocessing = 0;
\t\t};
`;
insertBefore('/* End PBXSourcesBuildPhase section */',
  phase(P.editSources, 'PBXSourcesBuildPhase', 'Sources', [
    `${B.editSwift} /* PhotoEditingViewController.swift in Sources */`,
    `${B.sharedEdit} /* ExtensionRestore.swift in Sources */`,
    `${B.coremlEdit} /* PhotoLiftCoreML.mm in Sources */`,
    ...MODELS.map((m, i) => `${B.modelsEdit[i]} /* ${m}.mlpackage in Sources */`),
  ]) +
  phase(P.shareSources, 'PBXSourcesBuildPhase', 'Sources', [
    `${B.shareSwift} /* ShareViewController.swift in Sources */`,
    `${B.sharedShare} /* ExtensionRestore.swift in Sources */`,
    `${B.coremlShare} /* PhotoLiftCoreML.mm in Sources */`,
    ...MODELS.map((m, i) => `${B.modelsShare[i]} /* ${m}.mlpackage in Sources */`),
  ]));
insertBefore('/* End PBXFrameworksBuildPhase section */',
  phase(P.editFrameworks, 'PBXFrameworksBuildPhase', 'Frameworks', []) +
  phase(P.shareFrameworks, 'PBXFrameworksBuildPhase', 'Frameworks', []));
insertBefore('/* End PBXResourcesBuildPhase section */',
  phase(P.editResources, 'PBXResourcesBuildPhase', 'Resources', [`${B.editPriv} /* PrivacyInfo.xcprivacy in Resources */`]) +
  phase(P.shareResources, 'PBXResourcesBuildPhase', 'Resources', [`${B.sharePriv} /* PrivacyInfo.xcprivacy in Resources */`]));

addToList(`${RUNNER_SOURCES} /* Sources */ = {`, 'files', `${B.coremlRunner} /* PhotoLiftCoreML.mm in Sources */`);
addToList(`${RUNNER_RESOURCES} /* Resources */ = {`, 'files', `${B.runnerPriv} /* PrivacyInfo.xcprivacy in Resources */`);

// ---- groups ----------------------------------------------------------------
const group = (idv, name, p, kids) => `\t\t${idv} /* ${name} */ = {
\t\t\tisa = PBXGroup;
\t\t\tchildren = (
${kids.map((k) => `\t\t\t\t${k},\n`).join('')}\t\t\t);
\t\t\t${p ? `path = ${p};` : `name = ${name};`}
\t\t\tsourceTree = "<group>";
\t\t};
`;
insertBefore('/* End PBXGroup section */',
  group(G.shared, 'PixelLiftShared', 'PixelLiftShared', [`${F.sharedSwift} /* ExtensionRestore.swift */`, `${F.bridge} /* ExtensionBridging.h */`]) +
  group(G.edit, 'PixelLiftEdit', 'PixelLiftEdit', [`${F.editSwift} /* PhotoEditingViewController.swift */`, `${F.editPlist} /* Info.plist */`, `${F.editEnt} /* PixelLiftEdit.entitlements */`, `${F.editPriv} /* PrivacyInfo.xcprivacy */`]) +
  group(G.share, 'PixelLiftShare', 'PixelLiftShare', [`${F.shareSwift} /* ShareViewController.swift */`, `${F.sharePlist} /* Info.plist */`, `${F.shareEnt} /* PixelLiftShare.entitlements */`, `${F.sharePriv} /* PrivacyInfo.xcprivacy */`]) +
  group(G.models, 'CoreMLModels', null, MODELS.map((m, i) => `${F.models[i]} /* ${m}.mlpackage */`)));
replaceOnce('\t\t\t\tPL000000000000000000001F /* Frameworks */,\n\t\t\t);',
  `\t\t\t\tPL000000000000000000001F /* Frameworks */,\n\t\t\t\t${G.shared} /* PixelLiftShared */,\n\t\t\t\t${G.edit} /* PixelLiftEdit */,\n\t\t\t\t${G.share} /* PixelLiftShare */,\n\t\t\t\t${G.models} /* CoreMLModels */,\n\t\t\t);`);
replaceOnce('\t\t\t\t331C8081294A63A400263BE5 /* RunnerTests.xctest */,\n\t\t\t);\n\t\t\tname = Products;',
  `\t\t\t\t331C8081294A63A400263BE5 /* RunnerTests.xctest */,\n\t\t\t\t${F.editAppex} /* PixelLiftEdit.appex */,\n\t\t\t\t${F.shareAppex} /* PixelLiftShare.appex */,\n\t\t\t);\n\t\t\tname = Products;`);
replaceOnce('\t\t\t\tPL000000000000000000000B /* InfoPlist.strings */,\n',
  `\t\t\t\tPL000000000000000000000B /* InfoPlist.strings */,\n\t\t\t\t${F.coremlH} /* PhotoLiftCoreML.h */,\n\t\t\t\t${F.coremlMM} /* PhotoLiftCoreML.mm */,\n\t\t\t\t${F.runnerEnt} /* Runner.entitlements */,\n\t\t\t\t${F.runnerPriv} /* PrivacyInfo.xcprivacy */,\n`);
replaceOnce('\t\t\t\tPL0000000000000000000006 /* photolift_core.h */,\n',
  `\t\t\t\tPL0000000000000000000006 /* photolift_core.h */,\n\t\t\t\t${F.tiling} /* photolift_tiling.h */,\n`);

// ---- targets ---------------------------------------------------------------
const target = (idv, name, cfgList, phases, appex) => `\t\t${idv} /* ${name} */ = {
\t\t\tisa = PBXNativeTarget;
\t\t\tbuildConfigurationList = ${cfgList} /* Build configuration list for PBXNativeTarget "${name}" */;
\t\t\tbuildPhases = (
${phases.map((p) => `\t\t\t\t${p},\n`).join('')}\t\t\t);
\t\t\tbuildRules = (
\t\t\t);
\t\t\tdependencies = (
\t\t\t);
\t\t\tname = ${name};
\t\t\tproductName = ${name};
\t\t\tproductReference = ${appex} /* ${name}.appex */;
\t\t\tproductType = "com.apple.product-type.app-extension";
\t\t};
`;
insertBefore('/* End PBXNativeTarget section */',
  target(T.edit, 'PixelLiftEdit', C.editList, [`${P.editSources} /* Sources */`, `${P.editFrameworks} /* Frameworks */`, `${P.editResources} /* Resources */`], F.editAppex) +
  target(T.share, 'PixelLiftShare', C.shareList, [`${P.shareSources} /* Sources */`, `${P.shareFrameworks} /* Frameworks */`, `${P.shareResources} /* Resources */`], F.shareAppex));
replaceOnce(
`\t\t\t\t9705A1C41CF9048500538489 /* Embed Frameworks */,
\t\t\t\t3B06AD1E1E4923F5004D2608 /* Thin Binary */,
\t\t\t);
\t\t\tbuildRules = (
\t\t\t);
\t\t\tdependencies = (
\t\t\t);
\t\t\tname = Runner;`,
`\t\t\t\t9705A1C41CF9048500538489 /* Embed Frameworks */,
\t\t\t\t${P.embed} /* Embed Foundation Extensions */,
\t\t\t\t3B06AD1E1E4923F5004D2608 /* Thin Binary */,
\t\t\t);
\t\t\tbuildRules = (
\t\t\t);
\t\t\tdependencies = (
\t\t\t\t${X.depEdit} /* PBXTargetDependency */,
\t\t\t\t${X.depShare} /* PBXTargetDependency */,
\t\t\t);
\t\t\tname = Runner;`);
replaceOnce(
`\t\t\t\t\t97C146ED1CF9000F007C117D = {
\t\t\t\t\t\tCreatedOnToolsVersion = 7.3.1;
\t\t\t\t\t\tLastSwiftMigration = 1100;
\t\t\t\t\t};`,
`\t\t\t\t\t97C146ED1CF9000F007C117D = {
\t\t\t\t\t\tCreatedOnToolsVersion = 7.3.1;
\t\t\t\t\t\tLastSwiftMigration = 1100;
\t\t\t\t\t};
\t\t\t\t\t${T.edit} = {
\t\t\t\t\t\tCreatedOnToolsVersion = 15.0;
\t\t\t\t\t};
\t\t\t\t\t${T.share} = {
\t\t\t\t\t\tCreatedOnToolsVersion = 15.0;
\t\t\t\t\t};`);
replaceOnce(
`\t\t\t\t331C8080294A63A400263BE5 /* RunnerTests */,
\t\t\t);
\t\t};
/* End PBXProject section */`,
`\t\t\t\t331C8080294A63A400263BE5 /* RunnerTests */,
\t\t\t\t${T.edit} /* PixelLiftEdit */,
\t\t\t\t${T.share} /* PixelLiftShare */,
\t\t\t);
\t\t};
/* End PBXProject section */`);

// ---- build configurations ---------------------------------------------------
// Generated.xcconfig supplies FLUTTER_BUILD_NAME / FLUTTER_BUILD_NUMBER so the
// extensions' versions always equal the app's. Not Debug/Release.xcconfig:
// those would drag the Flutter plugin frameworks into the extensions.
function config(idc, name, folder, bundle, extra) {
  return `\t\t${idc} /* ${name} */ = {
\t\t\tisa = XCBuildConfiguration;
\t\t\tbaseConfigurationReference = ${GENERATED_XCCONFIG} /* Generated.xcconfig */;
\t\t\tbuildSettings = {
\t\t\t\tAPPLICATION_EXTENSION_API_ONLY = YES;
\t\t\t\tCLANG_CXX_LANGUAGE_STANDARD = "gnu++17";
\t\t\t\tCLANG_ENABLE_MODULES = YES;
\t\t\t\tCLANG_ENABLE_OBJC_ARC = YES;
\t\t\t\tCODE_SIGN_ENTITLEMENTS = ${folder}/${folder}.entitlements;
\t\t\t\tCODE_SIGN_STYLE = Automatic;
\t\t\t\tCOREML_CODEGEN_LANGUAGE = None;
\t\t\t\tCURRENT_PROJECT_VERSION = "$(FLUTTER_BUILD_NUMBER)";
\t\t\t\tGENERATE_INFOPLIST_FILE = NO;
\t\t\t\tHEADER_SEARCH_PATHS = (
\t\t\t\t\t"$(inherited)",
\t\t\t\t\t"$(PROJECT_DIR)/Runner",
\t\t\t\t\t"$(PROJECT_DIR)/../native",
\t\t\t\t);
\t\t\t\tINFOPLIST_FILE = ${folder}/Info.plist;
\t\t\t\tIPHONEOS_DEPLOYMENT_TARGET = 15.0;
\t\t\t\tLD_RUNPATH_SEARCH_PATHS = (
\t\t\t\t\t"$(inherited)",
\t\t\t\t\t"@executable_path/Frameworks",
\t\t\t\t\t"@executable_path/../../Frameworks",
\t\t\t\t);
\t\t\t\tMARKETING_VERSION = "$(FLUTTER_BUILD_NAME)";
\t\t\t\tPRODUCT_BUNDLE_IDENTIFIER = ${bundle};
\t\t\t\tPRODUCT_NAME = "$(TARGET_NAME)";
\t\t\t\tSKIP_INSTALL = YES;
\t\t\t\tSWIFT_EMIT_LOC_STRINGS = YES;
\t\t\t\tSWIFT_OBJC_BRIDGING_HEADER = PixelLiftShared/ExtensionBridging.h;
\t\t\t\tSWIFT_VERSION = 5.0;
\t\t\t\tTARGETED_DEVICE_FAMILY = 1;
${extra}\t\t\t};
\t\t\tname = ${name};
\t\t};
`;
}
const dbg = '\t\t\t\tSWIFT_ACTIVE_COMPILATION_CONDITIONS = DEBUG;\n\t\t\t\tSWIFT_OPTIMIZATION_LEVEL = "-Onone";\n';
const names = ['Debug', 'Release', 'Profile'];
insertBefore('/* End XCBuildConfiguration section */',
  names.map((nm, i) => config(C.edit[i], nm, 'PixelLiftEdit', 'com.noobclaw.photolift.Edit', i === 0 ? dbg : '')).join('') +
  names.map((nm, i) => config(C.share[i], nm, 'PixelLiftShare', 'com.noobclaw.photolift.Share', i === 0 ? dbg : '')).join(''));
const cfgList = (idv, name, ids) => `\t\t${idv} /* Build configuration list for PBXNativeTarget "${name}" */ = {
\t\t\tisa = XCConfigurationList;
\t\t\tbuildConfigurations = (
${ids.map((c, i) => `\t\t\t\t${c} /* ${names[i]} */,\n`).join('')}\t\t\t);
\t\t\tdefaultConfigurationIsVisible = 0;
\t\t\tdefaultConfigurationName = Release;
\t\t};
`;
insertBefore('/* End XCConfigurationList section */', cfgList(C.editList, 'PixelLiftEdit', C.edit) + cfgList(C.shareList, 'PixelLiftShare', C.share));

// Runner signs with the App Group entitlement in every configuration.
for (const cfg of ['249021D4217E4FDB00AE95B9', '97C147061CF9000F007C117D', '97C147071CF9000F007C117D']) {
  const anchor = `\t\t${cfg} /* `;
  const i = s.indexOf(anchor);
  if (i < 0) throw new Error('runner config missing ' + cfg);
  const key = 'ASSETCATALOG_COMPILER_APPICON_NAME = AppIcon;';
  const j = s.indexOf(key, i);
  s = s.slice(0, j) + key + '\n\t\t\t\tCODE_SIGN_ENTITLEMENTS = Runner/Runner.entitlements;' + s.slice(j + key.length);
}

fs.writeFileSync(proj, s);
console.log('extensions added');
