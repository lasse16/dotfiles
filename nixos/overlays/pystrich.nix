final: prev: {
  pythonPackagesExtensions = prev.pythonPackagesExtensions ++ [
    (python-final: python-prev: {
      pystrich = python-final.buildPythonPackage {
        pname = "pystrich";
        version = "0.20";

        src = final.fetchFromGitHub {
          owner = "mmulqueen";
          repo = "pyStrich";
          rev = "0c54048421a1f9e6e150aba7f51dabfd28f21c7e"; # tag 0.20
          hash = "sha256-08IKFJfcK0I+phUejUY7FHh2a7efR+UKrj+tsKEwSJ4=";
        };

        pyproject = true;
        build-system = [ python-final.hatchling ];
        dependencies = [
          python-final.pillow # hard dependency in 0.20 (PNG output)
          python-final.typing-extensions
        ];
        # pystrich 0.20 pins pillow>=12.3.0 but nixpkgs ships an older one;
        # pillow is only used for PNG output, so the older version is fine
        pythonRelaxDeps = [ "pillow" ];

        # upstream tests need extra dev deps (hypothesis, zxing-cpp, ezdxf, ...)
        doCheck = false;

        meta = with final.lib; {
          description = "Pure-Python 1D/2D barcode generator (Data Matrix, QR Code, ...)";
          homepage = "https://github.com/mmulqueen/pyStrich";
          license = licenses.asl20;
          mainProgram = "pystrich";
        };
      };
    })
  ];
}
