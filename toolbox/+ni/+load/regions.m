function R = regions (data)
	if isa(data, 'ni.types.Dataset')
		data = getReference(data);
	else
		data = getReference(ni.load.dataset(data));
	end
	assert(~any([data.type] == ni.types.DatasetType.TimeSeries), 'Time series are not allowed.');
	R = cell(size(data));
	for i=1:numel(data)
		if data(i).type == ni.types.DatasetType.Map
			R{i} = ni.region.Map(data(i));
		else
			R{i} = ni.region.Label(data(i));
		end
	end
	R = cat(2, R{:});
end
