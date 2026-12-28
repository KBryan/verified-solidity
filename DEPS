NODE_VERSION=16.14.0-alpine3.15
NODE_IMAGE=node:${NODE_VERSION}
DEBIAN_NODE_VERSION=17.5.0-buster-slim
DEBIAN_NODE_IMAGE=node:${DEBIAN_NODE_VERSION}
SOLC_VERSION=0.8.26
SOLC_IMAGE=ethereum/solc:${SOLC_VERSION}-alpine
ALPINE_VERSION=3.15.0
ALPINE_IMAGE=alpine:${ALPINE_VERSION}
Z3_VERSION=4.12.5
# The files that CI and the setup guide download; update them with the versions
# above. Those of solc are also in https://binaries.soliditylang.org (list.json).
# z3 publishes none, so these are of the files as downloaded on 2026-12-25.
SOLC_LINUX_SHA256=d5f23436f443edb85d8e76906d12f0a86ce0490e7663a9e608efeb7a93f149ef
SOLC_MACOS_SHA256=0ff016aef2396b12d1fc65429d8ea6cf53c2ee4b041bb8925644615ee1c30ab9
Z3_LINUX_X64_SHA256=f036574d5e2029c9204fff3503cfe68ddf41fa6fdebb39beed99e1bf355b7fee
Z3_MACOS_ARM64_SHA256=dff1bb8dc0544cd71ae91430f76013f9675bcefd9147be433b663490bf1a30d0
Z3_MACOS_X64_SHA256=bdae89502a83f564e4b8da490e5f2596f1e6fa24196c98f5b8544b25c1775794
# Two releases that prove some false claims. scripts/check-verum-false-claims.py
# --self-test must notice that.
REACHC_0_1_14_LINUX_X64_SHA256=43623c289ccbe66780cf8772ab40e3c8487c70795181d3c8ef0b93028f6c275d
REACHC_0_1_14_MACOS_ARM64_SHA256=6f040e9ccdfea5038a2e5af5164b5967dbba0a0ef71e752b212efec1de81f5ad
REACHC_0_1_15_LINUX_X64_SHA256=eca42cd0d95b30d97a443eed62a1f3ecd55a6c069b9aeefab9a5c781cef3b487
REACHC_0_1_15_MACOS_ARM64_SHA256=10a8adc2e36a40fa6cd54c170388a2ae353a5bf1065e4f9071aa5e3f4aeb34cf
# Runs the tests of the emitted contracts, in CI only. Its name does not start with
# FOUNDRY_, because forge reads such variables as settings.
FORGE_VERSION=1.11.0
GOLANG_VERSION=1.18.4-alpine3.15
GOLANG_IMAGE=golang:${GOLANG_VERSION}
DEBIAN_VERSION=buster-slim
DEBIAN_IMAGE=debian:${DEBIAN_VERSION}
DOCS_IMAGE_VERSION=17-alpine3.15
DOCS_IMAGE=node:${DOCS_IMAGE_VERSION}
CYPRESS_IMAGE_VERSION=14.17.0
CYPRESS_IMAGE=cypress/base:${CYPRESS_IMAGE_VERSION}
UBUNTU_IMAGE_VERSION=20.04
UBUNTU_IMAGE=ubuntu:${UBUNTU_IMAGE_VERSION}
DOTNET_SDK_VERSION=6.0-alpine3.14
DOTNET_SDK_IMAGE=mcr.microsoft.com/dotnet/sdk:${DOTNET_SDK_VERSION}
DOTNET_RUNTIME_IMAGE=mcr.microsoft.com/dotnet/runtime:${DOTNET_SDK_VERSION}
PYTHON_IMAGE_VERSION=3.8-alpine3.15
PYTHON_IMAGE=python:${PYTHON_IMAGE_VERSION}
# CI uses the copy in scripts/vendor/mo; update it together with these two.
MO_URL=https://raw.githubusercontent.com/tests-always-included/mo/40a715137c130736f25beea920097d56307dffeb/mo
MO_SHA256=2ced83493e63194f5ffc84fa82817c6c664b635e46de06d66d56bcacc019cda5
SHELLCHECK_VERSION=0.12.0
SHELLCHECK_SHA256=28827970d4166f58329182a0593f506ea54b40e34f18414ff43392baff9dc754
# Installs Lean for research/verum/formal/lean, which pins its own version of
# Lean. Nothing that compiles a program uses either.
ELAN_VERSION=4.5.0
ELAN_LINUX_SHA256=797beeb1244d07a6887942f85b32b5c03339c5a69adbb24ffa6ca747eb6bd5e4
