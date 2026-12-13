'use strict';
const capacity = 2;
function eligible(d) {
  return d.online === true && Number.isInteger(d.age) && d.age >= 0 && d.age < 60 &&
    Number.isInteger(d.load) && d.load >= 0 && d.load < capacity &&
    Number.isFinite(d.km) && d.km >= 0 && d.km <= 25 &&
    Number.isInteger(d.eta) && d.eta >= 1 && d.eta <= 45;
}
function rank(input) {
  const candidates = input.filter(eligible);
  const score = d => .5*d.eta/45 + .3*d.load/capacity + .2*d.km/25;
  const tie = (a,b) => a.eta-b.eta || a.id.localeCompare(b.id);
  const nearest = [...candidates].sort((a,b)=>a.km-b.km || tie(a,b))[0];
  const best = [...candidates].sort((a,b)=>score(a)-score(b) || tie(a,b))[0];
  return {candidates,nearest:nearest?.id ?? null, selected:best?.id ?? null,
    source:best?'weighted rule':'no eligible driver'};
}
const transitions = {placed:{accepted:'restaurant',rejected:'restaurant'},accepted:{preparing:'restaurant'},preparing:{ready:'restaurant'},assigned:{picked_up:'driver'},picked_up:{delivered:'driver'}};
module.exports={capacity,eligible,rank,transitions};
