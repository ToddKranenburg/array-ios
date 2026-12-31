#!/usr/bin/env python3
"""Regenerate Gather.xcodeproj using only Python's standard library."""
from pathlib import Path
import hashlib, json, plistlib
from xml.sax.saxutils import escape
ROOT = Path(__file__).resolve().parent
objects = {}
def uid(name): return hashlib.sha1(name.encode()).hexdigest()[:24].upper()
def obj(key_name, isa, **values):
    key = uid(key_name); objects[key] = dict(isa=isa, **values); return key

def group(name, files):
    refs = []
    for filename in files:
        ref = obj(name+'/'+filename, 'PBXFileReference', lastKnownFileType='sourcecode.swift', path=filename, sourceTree='<group>')
        refs.append(ref)
    return obj(name+'Group', 'PBXGroup', children=refs, path=name, sourceTree='<group>'), refs
shared, sr = group('Shared', ['Core.swift', 'CaptureIntent.swift'])
phone, pr = group('iPhone', ['GatherApp.swift', 'PhoneBridge.swift'])
watch, wr = group('Watch', ['GatherWatchApp.swift', 'WatchBridge.swift'])
products = []
targets = []
base = {'SWIFT_VERSION':'5.0', 'CLANG_ENABLE_MODULES':'YES', 'SWIFT_STRICT_CONCURRENCY':'minimal', 'CODE_SIGN_STYLE':'Automatic', 'CURRENT_PROJECT_VERSION':'1', 'MARKETING_VERSION':'0.1.0', 'VERSIONING_SYSTEM':'apple-generic'}
for name, folder, refs, bundle, sdk, family, minimum in [
    ('Gather','iPhone',sr+pr,'com.toddkranenburg.array','iphoneos','1','17.0'),
    ('GatherWatch','Watch',[sr[1]]+wr,'com.toddkranenburg.array.watchkitapp','watchos','4','10.0')]:
    product = obj(name+'Product','PBXFileReference', explicitFileType='wrapper.application', includeInIndex=0, path=name+'.app', sourceTree='BUILT_PRODUCTS_DIR')
    products.append(product)
    builds = [obj(name+ref+'Build','PBXBuildFile',fileRef=ref) for ref in refs]
    sources = obj(name+'Sources','PBXSourcesBuildPhase',buildActionMask=2147483647,files=builds,runOnlyForDeploymentPostprocessing=0)
    framework = obj(name+'Frameworks','PBXFrameworksBuildPhase',buildActionMask=2147483647,files=[],runOnlyForDeploymentPostprocessing=0)
    asset = obj(name+'Assets','PBXFileReference',lastKnownFileType='folder.assetcatalog',path='Assets.xcassets',sourceTree='<group>')
    objects[phone if name == 'Gather' else watch]['children'].append(asset)
    resourceBuild = obj(name+'AssetsBuild','PBXBuildFile',fileRef=asset)
    resources = obj(name+'Resources','PBXResourcesBuildPhase',buildActionMask=2147483647,files=[resourceBuild],runOnlyForDeploymentPostprocessing=0)
    configs=[]
    for mode in ['Debug','Release']:
        settings = dict(base, PRODUCT_NAME='$(TARGET_NAME)', PRODUCT_BUNDLE_IDENTIFIER=bundle, SDKROOT=sdk, TARGETED_DEVICE_FAMILY=family, INFOPLIST_FILE=folder+'/Info.plist', GENERATE_INFOPLIST_FILE='NO', ASSETCATALOG_COMPILER_APPICON_NAME='AppIcon', SWIFT_OPTIMIZATION_LEVEL='-Onone' if mode=='Debug' else '-O', DEBUG_INFORMATION_FORMAT='dwarf' if mode=='Debug' else 'dwarf-with-dsym', SWIFT_ACTIVE_COMPILATION_CONDITIONS='DEBUG' if mode=='Debug' else '', ENABLE_TESTABILITY='YES' if mode=='Debug' else 'NO')
        settings['IPHONEOS_DEPLOYMENT_TARGET' if sdk=='iphoneos' else 'WATCHOS_DEPLOYMENT_TARGET'] = minimum
        settings['SUPPORTED_PLATFORMS'] = 'iphoneos iphonesimulator' if sdk=='iphoneos' else 'watchos watchsimulator'
        if sdk=='watchos': settings['SKIP_INSTALL']='YES'
        configs.append(obj(name+mode,'XCBuildConfiguration',buildSettings=settings,name=mode))
    configlist=obj(name+'ConfigList','XCConfigurationList',buildConfigurations=configs,defaultConfigurationIsVisible=0,defaultConfigurationName='Release')
    target=obj(name+'Target','PBXNativeTarget',buildConfigurationList=configlist,buildPhases=[sources,framework,resources],buildRules=[],dependencies=[],name=name,productName=name,productReference=product,productType='com.apple.product-type.application')
    targets.append(target)
# Embed and build the companion alongside the phone app.
proxy=obj('WatchProxy','PBXContainerItemProxy',containerPortal=uid('Project'),proxyType=1,remoteGlobalIDString=targets[1],remoteInfo='GatherWatch')
dependency=obj('WatchDependency','PBXTargetDependency',target=targets[1],targetProxy=proxy)
objects[targets[0]]['dependencies']=[dependency]
embedbuild=obj('EmbedWatchBuild','PBXBuildFile',fileRef=products[1],settings={'ATTRIBUTES':['RemoveHeadersOnCopy']})
embed=obj('EmbedWatch','PBXCopyFilesBuildPhase',buildActionMask=2147483647,dstPath='$(CONTENTS_FOLDER_PATH)/Watch',dstSubfolderSpec=16,files=[embedbuild],name='Embed Watch Content',runOnlyForDeploymentPostprocessing=0)
objects[targets[0]]['buildPhases'].append(embed)
productgroup=obj('Products','PBXGroup',children=products,name='Products',sourceTree='<group>')
main=obj('Main','PBXGroup',children=[shared,phone,watch,productgroup],sourceTree='<group>')
configs=[obj('Project'+mode,'XCBuildConfiguration',buildSettings={'CLANG_ENABLE_MODULES':'YES','SWIFT_VERSION':'5.0'},name=mode) for mode in ['Debug','Release']]
configlist=obj('ProjectConfig','XCConfigurationList',buildConfigurations=configs,defaultConfigurationIsVisible=0,defaultConfigurationName='Release')
project=obj('Project','PBXProject',attributes={'BuildIndependentTargetsInParallel':'YES','LastUpgradeCheck':'1600','TargetAttributes':{t:{'CreatedOnToolsVersion':'16.0'} for t in targets}},buildConfigurationList=configlist,compatibilityVersion='Xcode 14.0',developmentRegion='en',hasScannedForEncodings=0,knownRegions=['en','Base'],mainGroup=main,productRefGroup=productgroup,projectDirPath='',projectRoot='',targets=targets)
def encode(value, indent=0):
    if isinstance(value, dict):
        return '{\n'+''.join('\t'*(indent+1)+json.dumps(str(k))+' = '+encode(v,indent+1)+';\n' for k,v in value.items())+'\t'*indent+'}'
    if isinstance(value,list): return '('+', '.join(encode(v,indent) for v in value)+')'
    if isinstance(value,int): return str(value)
    return json.dumps(value)
proj=ROOT/'Gather.xcodeproj'; proj.mkdir(exist_ok=True)
(proj/'project.pbxproj').write_text('// !$*UTF8*$!\n'+encode({'archiveVersion':1,'classes':{},'objectVersion':56,'objects':objects,'rootObject':project})+'\n')
for name, target in zip(['Gather','GatherWatch'],targets):
    ref=f'<BuildableReference BuildableIdentifier="primary" BlueprintIdentifier="{target}" BuildableName="{name}.app" BlueprintName="{name}" ReferencedContainer="container:Gather.xcodeproj"/>'
    xml=f'''<?xml version="1.0" encoding="UTF-8"?>
<Scheme LastUpgradeVersion="1600" version="1.3">
<BuildAction parallelizeBuildables="YES" buildImplicitDependencies="YES"><BuildActionEntries><BuildActionEntry buildForTesting="YES" buildForRunning="YES" buildForProfiling="YES" buildForArchiving="YES" buildForAnalyzing="YES">{ref}</BuildActionEntry></BuildActionEntries></BuildAction>
<TestAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.IDEFoundation.Launcher.LLDB" shouldUseLaunchSchemeArgsEnv="YES"><Testables/></TestAction>
<LaunchAction buildConfiguration="Debug" selectedDebuggerIdentifier="Xcode.DebuggerFoundation.Debugger.LLDB" selectedLauncherIdentifier="Xcode.IDEFoundation.Launcher.LLDB" launchStyle="0" useCustomWorkingDirectory="NO" ignoresPersistentStateOnLaunch="NO" debugDocumentVersioning="YES" debugServiceExtension="internal" allowLocationSimulation="YES"><BuildableProductRunnable runnableDebuggingMode="0">{ref}</BuildableProductRunnable></LaunchAction>
<ProfileAction buildConfiguration="Release" shouldUseLaunchSchemeArgsEnv="YES" useCustomWorkingDirectory="NO" debugDocumentVersioning="YES"><BuildableProductRunnable runnableDebuggingMode="0">{ref}</BuildableProductRunnable></ProfileAction>
<AnalyzeAction buildConfiguration="Debug"/><ArchiveAction buildConfiguration="Release" revealArchiveInOrganizer="YES"/>
</Scheme>'''
    d=proj/'xcshareddata/xcschemes'; d.mkdir(parents=True,exist_ok=True); (d/(name+'.xcscheme')).write_text(xml)
for folder in ['iPhone','Watch']:
    info={'CFBundleDevelopmentRegion':'en','CFBundleDisplayName':'array','CFBundleExecutable':'$(EXECUTABLE_NAME)','CFBundleIdentifier':'$(PRODUCT_BUNDLE_IDENTIFIER)','CFBundleInfoDictionaryVersion':'6.0','CFBundleName':'array','CFBundlePackageType':'APPL','CFBundleShortVersionString':'$(MARKETING_VERSION)','CFBundleVersion':'$(CURRENT_PROJECT_VERSION)'}
    if folder=='iPhone':
        info.update({'LSRequiresIPhoneOS':True,'UIApplicationSceneManifest':{'UIApplicationSupportsMultipleScenes':False},'UILaunchScreen':{},'UISupportedInterfaceOrientations':['UIInterfaceOrientationPortrait','UIInterfaceOrientationLandscapeLeft','UIInterfaceOrientationLandscapeRight']})
    else: info.update({'WKApplication':True,'WKCompanionAppBundleIdentifier':'com.toddkranenburg.array','WKRunsIndependentlyOfCompanionApp':False})
    (ROOT/folder/'Info.plist').write_bytes(plistlib.dumps(info))
print('Generated Gather.xcodeproj (iPhone + companion Watch targets).')
