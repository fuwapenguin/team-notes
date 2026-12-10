import {z} from "zod";

export const noteRefsSchema = z.object({
  authorId: z.string(),
  updatedBy: z.string(),
});
