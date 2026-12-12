{ inputs, ... }:
final: prev: {
  pythonPackagesExtensions = (prev.pythonPackagesExtensions or [ ]) ++ [
    (pyFinal: pyPrev: {
      flask-wtf = pyPrev.flask-wtf.overridePythonAttrs (old: {
        meta = old.meta // {
          broken = false;
        };
      });
    })
  ];
}
