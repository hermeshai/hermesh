// Pure projection and selection rules for a provider's default model, reasoning
// effort and (Codex) speed page. Mirrors iOS MachineAgentView.defaults.

export interface ProviderModelOptionDto {
  id: string;
  name: string;
  efforts: string[];
}

export interface ProviderDefaultsShape {
  title: string;
  loggedIn: boolean;
  modelsState: string;
  defaultModel: string;
  ownModel: string;
  defaultEffort: string;
  ownEffort: string;
  defaultSpeed: string;
  ownSpeed: string;
  models: ProviderModelOptionDto[];
}

export type ProviderModelsStateView = "picker" | "empty" | "error" | "unsupported" | "none";

/** A model's display name: its provider name, else its id. */
export function providerModelTitle(modelId: string, models: readonly ProviderModelOptionDto[]): string {
  if (modelId.length === 0) return "";
  const hit = models.find((mod) => mod.id === modelId);
  if (!hit) return modelId;
  return hit.name.length > 0 ? hit.name : hit.id;
}

/** Efforts the selected model supports; null when the model is not listed. */
export function providerEffortsForModel(
  models: readonly ProviderModelOptionDto[],
  modelId: string,
): string[] | null {
  const hit = models.find((mod) => mod.id === modelId);
  return hit ? [...hit.efforts] : null;
}

/** The effort menu choices for the default model, else the first model with efforts. */
export function providerEffortChoices(p: ProviderDefaultsShape): string[] {
  const effectiveModel = p.defaultModel.length > 0 ? p.defaultModel : p.ownModel;
  const selected = providerEffortsForModel(p.models, effectiveModel);
  if (selected !== null) return selected;
  const fallback = p.models.find((mod) => mod.efforts.length > 0);
  return fallback ? [...fallback.efforts] : [];
}

/** Whether any model offers a reasoning effort (the picker's visibility). */
export function providerHasEffortPicker(p: ProviderDefaultsShape): boolean {
  return p.models.some((mod) => mod.efforts.length > 0);
}

/** After picking a model ("" = same as own), an unsupported effort goes back to own. */
export function providerEffortAfterModelChange(p: ProviderDefaultsShape, nextModel: string): string {
  if (p.defaultEffort.length === 0) return p.defaultEffort;
  const target = nextModel.length > 0 ? nextModel : p.ownModel;
  const allowed = providerEffortsForModel(p.models, target);
  if (allowed !== null && !allowed.includes(p.defaultEffort)) return "";
  return p.defaultEffort;
}

/** Which empty/no-model presentation the page shows when the agent is usable. */
export function providerModelsStateView(p: ProviderDefaultsShape): ProviderModelsStateView {
  if (p.models.length > 0) return "picker";
  if (!p.loggedIn) return "none";
  if (p.modelsState === "known") return "empty";
  if (p.modelsState === "error") return "error";
  if (p.modelsState === "unsupported") return "unsupported";
  return "none";
}
