import {setGlobalOptions} from "firebase-functions/v2/options";
import {initializeApp} from "firebase-admin/app";

initializeApp();

setGlobalOptions({maxInstances: 10, region: "europe-west4"});

// Last, so the CommonJS output loads the functions after the global options are set.
export * from "./all_functions";
