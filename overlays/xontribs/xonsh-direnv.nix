{ pkgs, python3Packages }:

python3Packages.buildPythonPackage rec {
  pname = "xonsh-direnv";
  version = "1.6.5";
  src = pkgs.fetchFromGitHub {
    owner = "74th";
    repo = "xonsh-direnv";
    rev = version;
    sha256 = "sha256-huBJ7WknVCk+WgZaXHlL+Y1sqsn6TYqMP29/fsUPSyU=";
  };
  pyproject = true;
  build-system = [ python3Packages.setuptools ];
  propagatedBuildInputs = [ pkgs.direnv ];
  meta = {
    homepage = "https://github.com/74th/xonsh-direnv";
    license = pkgs.lib.licenses.mit;
    description = "xonsh direnv";
  };
}
