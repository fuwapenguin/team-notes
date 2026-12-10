import {z} from "zod";

export const emptyRequestSchema = z.union([z.strictObject({}), z.null(), z.undefined()]);
