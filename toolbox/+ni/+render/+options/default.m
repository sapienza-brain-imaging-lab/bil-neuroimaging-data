function options = default (dataset, arg)
	arguments
		dataset(1,1)	ni.types.Dataset
		arg.overlay		logical = false
	end

	switch dataset.type
		case ni.types.DatasetType.Map
			options = ni.render.options.MapRenderOptions('overlay', arg.overlay);
		case ni.types.DatasetType.Label
			options = ni.render.options.LabelRenderOptions;
		case ni.types.DatasetType.TimeSeries
			options = ni.render.options.MapRenderOptions;
	end
end