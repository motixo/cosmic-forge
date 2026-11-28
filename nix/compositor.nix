{
  lib,
  fetchFromGitHub,
  gitMinimal,
  cosmic-comp,
  pinnedCompositor,
  python3,
}:

let
  engine = lib.importJSON ../engine/release.json;
  version = pinnedCompositor.version;
  commit = engine.sources.${version};
in
assert lib.assertMsg
  (engine.sources ? ${version} && cosmic-comp.version == version
    && cosmic-comp.src.outputHash == pinnedCompositor.src.outputHash)
  "COSMIC Forge requires the tested cosmic-comp ${version} source. Use Forge's pinned Nixpkgs input.";
cosmic-comp.overrideAttrs (old: {
  # Keep the nixpkgs content hash and fetch the exact commit declared by Forge.
  src = fetchFromGitHub {
    owner = "pop-os";
    repo = "cosmic-comp";
    rev = commit;
    hash = pinnedCompositor.src.outputHash;
    name = "cosmic-comp-${commit}-source";
  };

  env = (old.env or { }) // {
    CARGO_PROFILE_RELEASE_LTO = "thin";
  };
  cargoTestFlags = (old.cargoTestFlags or [ ]) ++ [ "--lib" ];

  nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [ gitMinimal python3 ];

  prePatch = (old.prePatch or "") + ''
    export forgeSmithayVendor="$cargoDepsCopy"
  '';

  # Cargo's vendor hook verifies the original lockfile at the end of patchPhase.
  preBuild = ''
    python3 ${../engine}/build.py --cosmic-version ${lib.escapeShellArg version} \
      --prepared-source . --smithay-vendor "$forgeSmithayVendor" --prepare-only
  '' + (old.preBuild or "");

  postFixup = (old.postFixup or "") + ''
    test -x "$out/bin/.cosmic-comp-wrapped"
  '';
})
