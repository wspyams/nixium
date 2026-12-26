// Only autoconfig has these
type Preference = boolean | number | string;
declare const clearPref: (name: string) => void;
declare const defaultPref: (name: string, value: Preference) => void;
declare const lockPref: (name: string, value: Preference) => void;
declare const unlockPref: (name: string) => void;

interface nsIFile {
  readonly fileSize: number;
  readonly lastModifiedTime: number;
  readonly leafName: string;
  readonly parent: nsIFile;
  append(name: string): void;
  clone(): nsIFile;
  create(type: number, permissions: number): void;
  exists(): boolean;
  initWithPath(path: string): void;
  isFile(): boolean;
  isSpecial(): boolean;
  isSymlink(): boolean;
  moveTo(directory: nsIFile | null, name: string): void;
  remove(recursive: boolean): void;
}
interface nsICryptoHash {
  init(algorithm: number): void;
  update(bytes: number[], length: number): void;
  finish(isBase64: boolean): string;
}
interface nsIFileOutputStream {
  init(file: nsIFile, flags: number, permissions: number, behavior: number): void;
  write(text: string, length: number): void;
  close(): void;
  QueryInterface(iid: typeof Ci.nsISafeOutputStream): { finish(): void };
}

declare const Ci: {
  nsICookie: Record<
    "SAMESITE_LAX" | "SAMESITE_NONE" | "SAMESITE_STRICT" | "SCHEME_HTTP" | "SCHEME_HTTPS",
    number
  >;
  nsICookieValidation: { eOK: number };
  nsICryptoHash: { SHA256: number };
  nsIFile: { DIRECTORY_TYPE: number };
  nsIFileOutputStream: object;
  nsISafeOutputStream: object;
  nsITimer: { TYPE_ONE_SHOT: number };
  nsIToolkitProfileService: object;
};
interface Class<T> {
  createInstance(iid: object): T;
  getService(iid: object): T;
}
declare const Cc: {
  "@mozilla.org/file/local;1": Class<nsIFile>;
  "@mozilla.org/network/file-output-stream;1": Class<nsIFileOutputStream>;
  "@mozilla.org/network/safe-file-output-stream;1": Class<nsIFileOutputStream>;
  "@mozilla.org/security/hash;1": Class<nsICryptoHash>;
  "@mozilla.org/timer;1": Class<{
    initWithCallback(callback: () => void, delay: number, type: number): void;
    cancel(): void;
  }>;
  "@mozilla.org/toolkit/profile-service;1": Class<{ currentProfile: { name: string } | null }>;
};
declare const Cu: {
  importGlobalProperties(names: string[]): void;
  readUTF8File(file: nsIFile): string;
  reportError(error: unknown): void;
};

interface IDBFactory {
  openForPrincipal(principal: Principal, name: string): IDBOpenDBRequest;
}
interface NativeCookie {
  readonly name: string;
  readonly value: string;
  readonly host: string;
  readonly path: string;
  readonly expiry: number;
  readonly isSession: boolean;
}
interface Principal {
  readonly origin: string;
}
interface WindowlessBrowser {
  readonly docShell: {
    readonly domWindow: { readonly localStorage: Storage };
    createAboutBlankDocumentViewer(principal: Principal, partitioned: Principal): void;
  };
  close(): void;
}
interface Container {
  userContextId: number;
  name: string;
}
interface ZenTheme {
  type: string;
  gradientColors: object[];
  opacity: number;
  texture: number;
  textureType: string;
}
interface ZenWorkspace {
  uuid: string;
  name: string;
  icon?: string;
  containerTabId: number;
  theme: ZenTheme;
}
interface ZenWindow extends Window {
  readonly KeyEvent: object;
  readonly SessionStore: { getCurrentState(update: boolean): object };
  readonly ZenWorkspaceBookmarksStorage: {
    getBookmarkGuidsByWorkspace(): Promise<Record<string, string[]>>;
  };
  readonly gZenSpaceRoutingManager: {
    getAllRoutes(): object[];
    getDefaultExternalRoute(): unknown;
  };
  readonly gZenThemePicker: { onWorkspaceChange(workspace: ZenWorkspace): void };
  readonly gZenWindowSync: { propagateWorkspacesToAllWindows(workspaces: ZenWorkspace[]): void };
  readonly gZenWorkspaces: {
    readonly privateWindowOrDisabled: boolean;
    readonly promiseInitialized: Promise<void>;
    getWorkspaces(): ZenWorkspace[];
    propagateWorkspaces(workspaces: ZenWorkspace[]): Promise<void>;
  };
}
declare const Services: {
  appShell: { createWindowlessBrowser(isChrome: boolean): WindowlessBrowser };
  cookies: {
    add(
      host: string,
      path: string,
      name: string,
      value: string,
      isSecure: boolean,
      isHttpOnly: boolean,
      isSession: boolean,
      expiry: number, // in milliseconds
      originAttributes: object,
      sameSite: number,
      scheme: number,
      isPartitioned: boolean,
    ): { readonly result: number; readonly errorString: string };
    getCookiesFromHost(host: string, originAttributes: object): NativeCookie[];
    remove(host: string, name: string, path: string, originAttributes: object): void;
  };
  dirsvc: { get(name: string, iid: object): nsIFile };
  io: { newFileURI(file: nsIFile): { readonly spec: string } };
  obs: {
    addObserver(observer: (subject: { wrappedJSObject: Container }) => void, topic: string): void;
    addObserver(
      observer: (window: ZenWindow) => void,
      topic: "browser-delayed-startup-finished",
    ): void;
    removeObserver(observer: (window: ZenWindow) => void, topic: string): void;
  };
  prefs: {
    readonly PREF_INVALID: number;
    clearUserPref(name: string): void;
    getBoolPref(name: string, fallback?: boolean): boolean;
    getChildList(branch: string): string[];
    getIntPref(name: string): number;
    getPrefType(name: string): number;
    getStringPref(name: string, fallback?: string): string;
    prefHasUserValue(name: string): boolean;
    savePrefFile(file: null): void;
    setBoolPref(name: string, value: boolean): void;
    setIntPref(name: string, value: number): void;
    setStringPref(name: string, value: string): void;
  };
  scriptSecurityManager: { createContentPrincipalFromOrigin(origin: string): Principal };
  tm: { spinEventLoopUntilOrQuit(reason: string, isDone: () => boolean): void };
  uuid: { generateUUID(): { toString(): string } };
};

declare const IOUtils: {
  exists(path: string): Promise<boolean>;
  makeDirectory(path: string, options: { permissions: number }): Promise<void>;
  move(path: string, target: string): Promise<void>;
  readJSON(path: string): Promise<unknown>;
  readUTF8(path: string): Promise<string>;
  stat(path: string): Promise<{ type: string }>;
  writeJSON(
    path: string,
    value: unknown,
    options: { tmpPath: string; flush: boolean },
  ): Promise<number>;
};
declare const PathUtils: {
  readonly profileDir: string;
  join(...parts: string[]): string;
  parent(path: string): string;
};

interface Extension {
  readonly id: string;
  readonly hasShutdown: boolean;
  readonly startupReason: string;
  readonly updateReason?: string;
  emit(event: string, ...values: unknown[]): unknown;
  hasPermission(name: string): boolean;
  runManifest(manifest: unknown): Promise<void>;
}
interface ExtensionStore {
  get(key: string): Promise<unknown>;
  put(value: unknown, key: string): Promise<unknown>;
  delete(key: string): Promise<void>;
}
interface ExtensionDatabase {
  readonly objectStoreNames: [string];
  get(keys: string[]): Promise<Record<string, unknown>>;
  transaction(
    name: string,
    mode: "readwrite",
  ): { abort(): void; objectStore(name: string): ExtensionStore; promiseComplete(): Promise<void> };
}

interface Modules {
  CustomKeys: {
    CustomKeys: {
      changeKey(id: string, keys: object): void;
      getDefaultKey(id: string): object | null;
      resetKey(id: string): void;
    };
  };
  ContextualIdentityService: {
    ContextualIdentityService: {
      create(name: string, icon: string, color: string): Container;
      getPublicIdentities(): Container[];
      getUserContextLabel(id: number): string;
      update(id: number, name: string, icon: string, color: string): boolean;
    };
  };
  ExtensionParent: {
    ExtensionParent: {
      apiManager: {
        on(event: "startup", listener: (event: string, extension: Extension) => void): void;
      };
    };
  };
  ExtensionStorageIDB: {
    ExtensionStorageIDB: {
      getStoragePrincipal(extension: Extension): Principal;
      notifyListeners(id: string, changes: object): void;
      open(principal: Principal, isPersistent: boolean): Promise<ExtensionDatabase>;
      selectBackend(context: { extension: Extension }): Promise<{ backendEnabled: boolean }>;
    };
  };
  ExtensionStorageSync: {
    extensionStorageSync: {
      get(extension: Extension, keys: string[]): Promise<Record<string, unknown>>;
      remove(extension: Extension, keys: string[]): Promise<void>;
      set(extension: Extension, values: Record<string, unknown>): Promise<void>;
    };
  };
}
declare const ChromeUtils: {
  importESModule<Name extends keyof Modules>(
    url: `${"resource://gre/modules" | "moz-src:///toolkit/components/contextualidentity" | "moz-src:///browser/components/customkeys"}/${Name}.sys.mjs`,
  ): Modules[Name];
};
