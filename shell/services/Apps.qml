pragma Singleton

import Quickshell

// Desktop entry lookup that works in bindings. Quickshell loads the
// entries asynchronously, a moment after startup, and heuristicLookup isn't
// a bindable property, so a binding that called it straight away kept its
// "not found" result (a raw MPRIS identity like "Mozilla zen-twilight"
// instead of the app's name). Reading the entry list first makes such
// bindings re-run when the entries arrive.
Singleton {
    function lookup(id: string): var {
        if (!id)
            return null;
        DesktopEntries.applications.values;
        return DesktopEntries.heuristicLookup(id);
    }
}
